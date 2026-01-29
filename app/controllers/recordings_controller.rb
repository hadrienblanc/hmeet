class RecordingsController < ApplicationController
  before_action :authenticate_user!
  before_action :set_room
  before_action :authorize_access!
  before_action :set_recording, only: [:show, :download, :stream]

  def index
    @recordings = @room.recordings.recent
  end

  def show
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
    if @recording.file_exists?
      send_file @recording.full_path,
                type: "audio/ogg",
                disposition: "inline"
    else
      head :not_found
    end
  end

  private

  def set_recording
    @recording = @room.recordings.find(params[:id])
  end

  def set_room
    @room = Room.find(params[:room_id])
  end

  def authorize_access!
    # Only room participants can view recordings
    unless @room.participants.exists?(user: current_user)
      redirect_to root_path, alert: "Acces non autorise"
    end
  end
end
