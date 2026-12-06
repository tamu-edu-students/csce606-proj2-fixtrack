class AddInspectionMeterAndNextPm < ActiveRecord::Migration[8.1]
  def change
    add_column :equipment_inspections, :meter_reading, :decimal, precision: 15, scale: 2
    add_column :equipment_inspections, :meter_unit, :string
    add_column :equipment_inspections, :next_pm_task, :text
    add_column :equipment_inspections, :next_pm_due_date, :date
  end
end
