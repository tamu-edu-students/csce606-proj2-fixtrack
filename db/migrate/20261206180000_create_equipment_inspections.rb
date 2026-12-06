class CreateEquipmentInspections < ActiveRecord::Migration[8.1]
  def change
    create_table :equipment_inspections do |t|
      t.references :equipment, null: false, foreign_key: { to_table: :equipment }
      t.references :inspector, null: false, foreign_key: { to_table: :users }
      t.json :ratings, null: false, default: {}
      t.text :notes
      t.timestamps
    end
  end
end
