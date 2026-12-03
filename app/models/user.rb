
class User < ApplicationRecord
  ROLES = %w[admin manager technician reporter].freeze
  MANAGER_PROVISIONABLE_ROLES = %w[technician reporter].freeze

  devise :database_authenticatable, :recoverable, :rememberable, :validatable

  validates :name, presence: true
  validates :role, inclusion: { in: ROLES }

  belongs_to :company

  has_many :repair_records,
           foreign_key: :technician_id,
           class_name: "RepairRecord"

  before_update :prevent_last_admin_demotion
  before_destroy :prevent_last_admin_destruction

  def admin?
    role == "admin"
  end

  def manager?
    role == "manager"
  end

  def technician?
    role == "technician"
  end

  def reporter?
    role == "reporter"
  end

  private

  def prevent_last_admin_demotion
    return unless role_in_database == "admin" && role != "admin"

    prevent_removing_last_admin
  end

  def prevent_last_admin_destruction
    return unless admin?

    prevent_removing_last_admin
  end

  def prevent_removing_last_admin
    admins = self.class.where(role: "admin").order(:id).lock.to_a
    other_admins = admins.reject { |admin| admin.id == id }
    return if other_admins.any?

    errors.add(:base, "The last Admin cannot be demoted or removed.")
    throw(:abort)
  end
end
