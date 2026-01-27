class RecordingsController < ApplicationController
  before_action :authenticate_user!
  before_action :set_room
  before_action :authorize_access!

  def index
    @recordings = @room.recordings.recent
  end

  def show
    @recording = @room.recordings.find(params[:id])
  end

  private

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
