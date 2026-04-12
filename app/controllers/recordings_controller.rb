class RecordingsController < ApplicationController
  before_action :set_room
  before_action :authorize_access!
  before_action :set_recording, only: [ :show, :download, :stream, :retry_transcription ]

  def index
    @recordings = @room.recordings.recent
  end

  def show
  end

  def all
    @recordings = @room.recordings.order(:started_at)
  end

  def download
    if @recording.file_exists?
      send_file @recording.full_path,
                filename: @recording.filename,
                type: "audio/ogg",
                disposition: "attachment"
    else
      redirect_to room_recording_path(@room, @recording), alert: "Fichier non disponible"
    end
  end

  def stream
    return head :not_found unless @recording.file_exists?

    file_path = @recording.full_path
    file_size = File.size(file_path)
    range = ByteRange.parse(request.headers["Range"], file_size)

    response.headers["Accept-Ranges"] = "bytes"

    if range.nil?
      response.headers["Content-Length"] = file_size.to_s
      send_file file_path, type: "audio/ogg", disposition: "inline"
    elsif range.satisfiable?
      send_partial_content(file_path, range, file_size)
    else
      head :range_not_satisfiable
    end
  end

  def retry_transcription
    unless @room.host?(current_user)
      return redirect_to room_recording_path(@room, @recording), alert: "Action réservée à l'hôte"
    end

    unless @recording.file_exists?
      return redirect_to room_recording_path(@room, @recording), alert: "Fichier audio non disponible"
    end

    @recording.update!(status: :processing, transcript: nil, summary: nil, todos: nil)
    TranscribeRecordingJob.perform_later(@recording.id)

    redirect_to room_recording_path(@room, @recording), notice: "Transcription relancée"
  end

  private

  def send_partial_content(file_path, range, file_size)
    response.headers["Content-Range"] = range.content_range_header
    response.headers["Content-Length"] = range.length.to_s
    response.headers["Content-Type"] = "audio/ogg"

    send_data IO.binread(file_path, range.length, range.start_byte),
              type: "audio/ogg",
              disposition: "inline",
              status: 206
  end

  def set_recording
    @recording = @room.recordings.find(params[:id])
  end

  def set_room
    @room = Room.find(params[:room_id])
  end

  def authorize_access!
    # Only accepted participants can view recordings — either signed-in
    # users matched by user_id, or guests matched by their session token.
    return if signed_in_participant? || guest_participant?

    redirect_to root_path, alert: "Accès non autorisé"
  end

  def signed_in_participant?
    return false unless user_signed_in?
    @room.participants.accepted.exists?(user: current_user)
  end

  def guest_participant?
    participant_id = session["participant_#{@room.id}"]
    token = session["participant_token_#{@room.id}"]
    return false unless participant_id && token

    @room.participants.accepted.exists?(id: participant_id, session_token: token)
  end
end
