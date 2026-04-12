class HomeController < ApplicationController
  before_action :authenticate_user!, only: [ :my_rooms ]

  def index
  end

  def my_rooms
    @created_rooms = current_user.rooms
                                 .includes(:participants, :recordings)
                                 .order(created_at: :desc)

    @joined_rooms = current_user.joined_rooms
                                .where(participants: { status: :accepted })
                                .where.not(user_id: current_user.id)
                                .includes(:participants, :recordings)
                                .order(created_at: :desc)
                                .distinct
  end
end
