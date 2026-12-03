class AddAdminRoleAndConstraintsToUsers < ActiveRecord::Migration[8.1]
  def change
    change_column_null :users, :role, false
    add_check_constraint :users,
                         "role IN ('admin', 'manager', 'technician', 'reporter')",
                         name: "users_role_valid"
  end
end
