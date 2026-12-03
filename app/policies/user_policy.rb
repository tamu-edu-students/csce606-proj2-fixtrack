class UserPolicy
  def initialize(user, record)
    @user = user
    @record = record
  end

  def index?
    %w[admin manager].include?(@user&.role)
  end

  def new?
    index?
  end

  def create?
    return false unless @user && @record
    return true if @user.role == "admin"

    @user.role == "manager" && User::MANAGER_PROVISIONABLE_ROLES.include?(@record.role)
  end

  def update_role?
    @user&.role == "admin" && @record&.company_id == @user.company_id
  end

  def assignable_roles
    @user&.role == "admin" ? User::ROLES : User::MANAGER_PROVISIONABLE_ROLES
  end
end
