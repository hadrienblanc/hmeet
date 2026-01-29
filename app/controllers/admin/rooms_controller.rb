class Admin::RoomsController < Admin::BaseController
  def index
    @rooms = Room.includes(:user, :participants, :recordings)
                 .order(created_at: :desc)
  end
end
