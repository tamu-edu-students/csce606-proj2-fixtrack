class EquipmentInspectionPolicy
  def initialize(user, _record)
    @user = user
  end

  def create?
    @user && %w[admin manager technician].include?(@user.role)
  end
end
