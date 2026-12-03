class HomeController < ApplicationController
  skip_before_action :authenticate_user!, only: [ :index ]

  def index
    if user_signed_in?
      if current_user.role == "manager"
        redirect_to users_path
      else
        redirect_to maintenance_tickets_path
      end
    else
      render :index
    end
  end
end
