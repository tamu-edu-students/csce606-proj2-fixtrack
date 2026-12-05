class AddEquipmentIdentificationAndPhoto < ActiveRecord::Migration[8.1]
  def change
    add_column :equipment, :model_number, :string
    add_column :equipment, :serial_number, :string
    add_column :equipment, :equipment_year, :integer
    add_column :equipment, :photo_data, :binary
    add_column :equipment, :photo_content_type, :string
  end
end
