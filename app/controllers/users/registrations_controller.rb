class Users::RegistrationsController < Devise::RegistrationsController
  before_action :set_manager_role, only: [ :create ]

  def new
    super
  end

  def create
    Rails.logger.debug "PARAMS: #{params.inspect}"
    Rails.logger.debug "USER PARAMS: #{params[:user].inspect}"

    build_resource(sign_up_params)

    if resource.save
      sign_up(resource_name, resource)
      redirect_to root_path, notice: "Account created successfully."
    else
      render :new, status: :unprocessable_entity
    end
  end

  private

  def set_manager_role
    params[:user] ||= {}
    params[:user][:role] = "manager"
  end

  def sign_up_params
    params.require(:user).permit(
      :name,
      :email,
      :company_name,
      :password,
      :password_confirmation,
      :role
    )
  end
end
