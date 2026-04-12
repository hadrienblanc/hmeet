class RoomsController < ApplicationController
  before_action :authenticate_user!, only: [ :create, :accept_participant, :reject_participant, :start_recording, :stop_recording, :end_room ]
  before_action :set_room, only: [ :show, :lobby, :waiting, :accept_participant, :reject_participant, :start_recording, :stop_recording, :end_room ]

  def create
    @room = current_user.rooms.create!
    # Creator becomes host and is automatically accepted
    @room.participants.create!(user: current_user, host: true, status: :accepted)
    session["joined_room_#{@room.id}"] = true
    redirect_to room_path(@room)
  end

  def lobby
    # Prevent lobby enumeration by room ID: the user must have arrived via
    # /join (with a valid code), be the host, or be an accepted participant.
    unless lobby_access_allowed?
      redirect_to root_path, alert: "Accès non autorisé"
      return
    end

    if @room.ended?
      redirect_to root_path, alert: "Cette réunion est terminée"
      nil
    end
  end

  def join
    @room = Room.find_by(code: params[:code]&.downcase)
    if @room
      # Mark that this session has proven knowledge of the room code.
      session["joined_room_#{@room.id}"] = true
      redirect_to lobby_room_path(@room)
    else
      redirect_to root_path, alert: "Room non trouvée"
    end
  end

  def waiting
    # Same access policy as lobby — prevent room-ID enumeration leading to
    # spam-creation of pending participants.
    unless lobby_access_allowed?
      redirect_to root_path, alert: "Accès non autorisé"
      return
    end

    @participant = find_or_create_participant
    return if @participant.nil? # Already redirected

    # Store participant id + token in session. For guests, the token prevents
    # session forgery (knowing only the sequential participant_id is not enough).
    session["participant_#{@room.id}"] = @participant.id
    session["participant_token_#{@room.id}"] = @participant.session_token if @participant.guest?

    # If already accepted, redirect to room
    if @participant.accepted?
      redirect_to room_path(@room)
      return
    end

    # Notify host of new pending participant
    if @participant.pending? && @participant.previously_new_record?
      broadcast_pending_update
    end
  end

  def show
    @participant = find_current_participant

    # Room ended - redirect to home
    if @room.ended?
      redirect_to root_path, alert: "Cette réunion est terminée"
      return
    end

    # Must be accepted to join
    unless @participant&.accepted?
      redirect_to waiting_room_path(@room)
      return
    end

    # Mark room as started when host joins
    if @room.host?(current_user) && @room.started_at.nil?
      @room.update!(started_at: Time.current)
    end

    @token = LivekitService.create_token(
      room_name: @room.code,
      participant_name: @participant.display_name,
      participant_identity: "participant_#{@participant.id}"
    )
    @livekit_url = LivekitService.ws_url
    render layout: "room"
  end

  def accept_participant
    return head :forbidden unless @room.host?(current_user)

    participant = @room.participants.find(params[:participant_id])
    participant.accepted!

    # Notify the waiting participant
    Turbo::StreamsChannel.broadcast_replace_to(
      "waiting_room_#{@room.id}_#{participant.id}",
      target: "waiting_status",
      partial: "rooms/accepted"
    )

    broadcast_pending_update
    head :ok
  end

  def reject_participant
    return head :forbidden unless @room.host?(current_user)

    participant = @room.participants.find(params[:participant_id])
    # Invalidate the session token so the rejected guest cannot silently
    # keep an active session and reuse it.
    participant.update!(status: :rejected, session_token: nil)

    # Notify the waiting participant
    Turbo::StreamsChannel.broadcast_replace_to(
      "waiting_room_#{@room.id}_#{participant.id}",
      target: "waiting_status",
      partial: "rooms/rejected"
    )

    broadcast_pending_update
    head :ok
  end

  def start_recording
    return head :forbidden unless @room.host?(current_user)
    return head :conflict if @room.recording?

    @room.start_recording!
    head :ok
  rescue StandardError => error
    Rails.logger.error "Recording failed: #{error.message}"
    head :service_unavailable
  end

  def stop_recording
    return head :forbidden unless @room.host?(current_user)
    return head :not_found unless @room.recording?

    @room.stop_recording!
    head :ok
  rescue StandardError => error
    Rails.logger.error "Stop recording failed: #{error.message}"
    head :service_unavailable
  end

  def end_room
    return head :forbidden unless @room.host?(current_user)

    # Ending the room is the primary action. Stopping the recording is a
    # best-effort side effect — if it fails we still mark the room as ended
    # so the user is not left in an inconsistent state. The ended_at check
    # is inside the lock to prevent a TOCTOU race with concurrent end_room
    # calls overwriting ended_at.
    @room.with_lock do
      return head :ok if @room.ended?

      begin
        @room.stop_recording! if @room.recording?
      rescue StandardError => error
        Rails.logger.error "Stop recording during end_room failed: #{error.message}"
      end

      @room.update!(ended_at: Time.current)
    end

    # Notify all connected participants so their page refreshes. Since the
    # room is now ended, the show action will redirect them home. The
    # broadcast is best-effort — a failure here must NOT flip the response
    # to 503 because the room is already ended server-side.
    begin
      Turbo::StreamsChannel.broadcast_refresh_to("room_#{@room.id}_lifecycle")
    rescue StandardError => broadcast_error
      Rails.logger.error "Lifecycle broadcast failed: #{broadcast_error.message}"
    end

    head :ok
  rescue StandardError => error
    Rails.logger.error "End room failed: #{error.message}"
    head :service_unavailable
  end

  private

  def set_room
    @room = Room.find(params[:id])
  end

  def lobby_access_allowed?
    # Host always has access
    return true if user_signed_in? && @room.host?(current_user)
    # Session flag set when arriving via /join with valid code
    return true if session["joined_room_#{@room.id}"]
    # Existing accepted participant
    existing = find_current_participant
    existing&.accepted?
  end

  def find_or_create_participant
    user_signed_in? ? find_or_create_user_participant : find_or_create_guest_participant
  end

  def find_or_create_user_participant
    participant = @room.participants.find_or_create_by(user: current_user) do |new_participant|
      new_participant.status = :pending
    end
    # Allow re-entry if previously rejected
    participant.update!(status: :pending) if participant.rejected?
    participant
  end

  GUEST_NAME_MAX_LENGTH = 50
  PENDING_PARTICIPANTS_LIMIT = 50

  def find_or_create_guest_participant
    existing = find_guest_participant_from_session
    return existing if existing

    name = params[:guest_name].to_s.strip
    if name.blank? || name.length > GUEST_NAME_MAX_LENGTH
      redirect_to lobby_room_path(@room), alert: "Veuillez entrer un nom valide"
      return nil
    end

    if @room.pending_participants.count >= PENDING_PARTICIPANTS_LIMIT
      redirect_to lobby_room_path(@room), alert: "Trop de demandes en attente, réessayez plus tard"
      return nil
    end

    @room.participants.create!(guest_name: name, status: :pending)
  end

  def find_guest_participant_from_session
    lookup_guest_participant_by_session
  end

  def find_current_participant
    if user_signed_in?
      @room.participants.find_by(user: current_user)
    else
      lookup_guest_participant_by_session
    end
  end

  # Look up the guest participant from the session, verifying the token
  # to prevent session forgery via participant_id enumeration.
  def lookup_guest_participant_by_session
    participant_id = session["participant_#{@room.id}"]
    token = session["participant_token_#{@room.id}"]
    return nil unless participant_id && token

    @room.participants.find_by(id: participant_id, session_token: token)
  end

  def broadcast_pending_update
    # Load pending participants once and reuse across the partial and
    # the badge — previously this queried 3 times (count + any? + each).
    pending = @room.pending_participants.includes(:user).to_a

    Turbo::StreamsChannel.broadcast_replace_to(
      "room_#{@room.id}_pending",
      target: "pending_participants",
      partial: "rooms/pending_participants",
      locals: { pending_participants: pending }
    )

    # Update notification badge
    Turbo::StreamsChannel.broadcast_replace_to(
      "room_#{@room.id}_pending",
      target: "pending-badge",
      html: %(<span id="pending-badge" class="absolute -top-1 -right-1 bg-red-500 text-white text-xs font-bold rounded-full w-5 h-5 flex items-center justify-center #{pending.empty? ? 'hidden' : ''}">#{pending.size}</span>)
    )
  end
end
