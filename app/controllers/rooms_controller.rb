class RoomsController < ApplicationController
  before_action :authenticate_user!
  before_action :set_room, only: [ :show, :lobby ]

  def create
    @room = current_user.rooms.create!
    redirect_to lobby_room_path(@room)
  end

  def lobby
  end

  def join
    @room = Room.find_by(code: params[:code]&.downcase)
    if @room
      redirect_to lobby_room_path(@room)
    else
      redirect_to root_path, alert: "Room non trouvee"
    end
  end

  def show
    @token = LivekitService.create_token(
      room_name: @room.code,
      participant_name: current_user.email,
      participant_identity: current_user.id.to_s
    )
    @livekit_url = LivekitService.ws_url
    render layout: "room"
  end

  private

  def set_room
    @room = Room.find(params[:id])
  end
end
