class RoomsController < ApplicationController
  before_action :authenticate_user!
  before_action :set_room, only: [:show, :lobby, :waiting, :accept_participant, :reject_participant]

  def create
    @room = current_user.rooms.create!
    # Creator becomes host and is automatically accepted
    @room.participants.create!(user: current_user, host: true, status: :accepted)
    redirect_to room_path(@room)
  end

  def lobby
  end

  def join
    @room = Room.find_by(code: params[:code]&.downcase)
    if @room
      redirect_to lobby_room_path(@room)
    else
      redirect_to root_path, alert: "Room non trouvée"
    end
  end

  def waiting
    @participant = @room.participants.find_or_create_by(user: current_user) do |p|
      p.status = :pending
    end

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
    @participant = @room.participants.find_by(user: current_user)

    # Must be accepted to join
    unless @participant&.accepted?
      redirect_to waiting_room_path(@room)
      return
    end

    @token = LivekitService.create_token(
      room_name: @room.code,
      participant_name: current_user.email,
      participant_identity: current_user.id.to_s
    )
    @livekit_url = LivekitService.ws_url
    render layout: "room"
  end

  def accept_participant
    return unless @room.host?(current_user)

    participant = @room.participants.find(params[:participant_id])
    participant.accepted!

    # Notify the waiting participant
    Turbo::StreamsChannel.broadcast_replace_to(
      "waiting_room_#{@room.id}_#{participant.user_id}",
      target: "waiting_status",
      partial: "rooms/accepted"
    )

    broadcast_pending_update
    head :ok
  end

  def reject_participant
    return unless @room.host?(current_user)

    participant = @room.participants.find(params[:participant_id])
    participant.rejected!

    # Notify the waiting participant
    Turbo::StreamsChannel.broadcast_replace_to(
      "waiting_room_#{@room.id}_#{participant.user_id}",
      target: "waiting_status",
      partial: "rooms/rejected"
    )

    broadcast_pending_update
    head :ok
  end

  private

  def set_room
    @room = Room.find(params[:id])
  end

  def broadcast_pending_update
    Turbo::StreamsChannel.broadcast_replace_to(
      "room_#{@room.id}_pending",
      target: "pending_participants",
      partial: "rooms/pending_participants",
      locals: { room: @room }
    )
  end
end
