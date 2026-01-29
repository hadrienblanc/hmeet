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

    if request.headers["Range"]
      range = request.headers["Range"].gsub("bytes=", "").split("-")
      start_byte = range[0].to_i
      end_byte = range[1].present? ? range[1].to_i : file_size - 1
      length = end_byte - start_byte + 1

      response.headers["Content-Range"] = "bytes #{start_byte}-#{end_byte}/#{file_size}"
      response.headers["Content-Length"] = length.to_s
      response.headers["Accept-Ranges"] = "bytes"
      response.headers["Content-Type"] = "audio/ogg"

      send_data IO.binread(file_path, length, start_byte),
                type: "audio/ogg",
                disposition: "inline",
                status: 206
    else
      response.headers["Accept-Ranges"] = "bytes"
      response.headers["Content-Length"] = file_size.to_s
      send_file file_path, type: "audio/ogg", disposition: "inline"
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
