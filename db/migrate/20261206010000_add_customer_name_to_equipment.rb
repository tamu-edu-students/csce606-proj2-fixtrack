class AddCustomerNameToEquipment < ActiveRecord::Migration[8.1]
  def change
    add_column :equipment, :customer_name, :string
  end
end
