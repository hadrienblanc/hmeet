class Admin::BaseController < ApplicationController
  before_action :authenticate_user!
  # TODO: Add admin check when roles are implemented
  # before_action :require_admin

  private

  # def require_admin
  #   redirect_to root_path unless current_user.admin?
  # end
end
