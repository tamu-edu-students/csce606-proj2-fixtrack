class PreventiveMaintenanceSchedulePolicy
  def initialize(user, _record)
    @user = user
  end

  def index?
    !@user.nil?
  end

  def create?
    @user && %w[admin manager].include?(@user.role)
  end

  alias_method :new?, :create?
end
