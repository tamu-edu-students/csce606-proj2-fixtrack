class UsersController < ApplicationController
  before_action :authenticate_user!
  before_action :set_user, only: :update_role

  rescue_from Pundit::NotAuthorizedError do
    head :forbidden
  end

  def new
    @user = current_user.company.users.build
    authorize @user, :new?
    prepare_form
  end

  def index
    authorize User
    @users = current_user.company.users.order(:name, :email)
  end

  def create
    @user = current_user.company.users.build(user_params)
    authorize @user, :create?

    if @user.save
      redirect_to manage_users_path, notice: "#{@user.role.capitalize} created successfully."
    else
      prepare_form
      render :new, status: :unprocessable_content
    end
  end

  def update_role
    authorize @user, :update_role?

    if @user.update(role: params.expect(user: [ :role ])[:role])
      redirect_to manage_users_path, notice: "#{@user.name}'s role updated to #{@user.role.capitalize}."
    else
      redirect_to manage_users_path, alert: @user.errors.full_messages.to_sentence
    end
  end

  private

  def set_user
    @user = current_user.company.users.find(params[:id])
  end

  def prepare_form
    @assignable_roles = policy(@user).assignable_roles
  end

  def user_params
    params.expect(user: [ :name, :email, :password, :password_confirmation, :role ])
  end
end
