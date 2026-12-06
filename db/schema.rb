# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_12_06_190000) do
  create_table "equipment_inspections", force: :cascade do |t|
    t.integer "equipment_id", null: false
    t.integer "inspector_id", null: false
    t.json "ratings", default: {}, null: false
    t.decimal "meter_reading", precision: 15, scale: 2
    t.string "meter_unit"
    t.text "next_pm_task"
    t.date "next_pm_due_date"
    t.text "notes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["equipment_id"], name: "index_equipment_inspections_on_equipment_id"
    t.index ["inspector_id"], name: "index_equipment_inspections_on_inspector_id"
  end
  create_table "companies", force: :cascade do |t|
    t.string "name"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "equipment", force: :cascade do |t|
    t.string "name", null: false
    t.string "asset_identifier", null: false
    t.text "description"
    t.string "location", null: false
    t.string "status", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.date "manufacture_date"
    t.text "specifications"
    t.string "model_number"
    t.string "serial_number"
    t.integer "equipment_year"
    t.binary "photo_data"
    t.string "photo_content_type"
    t.string "customer_name"
    t.index ["asset_identifier"], name: "index_equipment_on_asset_identifier", unique: true
  end

  create_table "maintenance_tickets", force: :cascade do |t|
    t.string "title", null: false
    t.text "description", null: false
    t.string "priority", null: false
    t.string "status", default: "submitted", null: false
    t.integer "equipment_id", null: false
    t.integer "reporter_id", null: false
    t.integer "assigned_technician_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["assigned_technician_id"], name: "index_maintenance_tickets_on_assigned_technician_id"
    t.index ["equipment_id"], name: "index_maintenance_tickets_on_equipment_id"
    t.index ["reporter_id"], name: "index_maintenance_tickets_on_reporter_id"
    t.index ["status"], name: "index_maintenance_tickets_on_status"
  end

  create_table "preventive_maintenance_schedules", force: :cascade do |t|
    t.integer "equipment_id", null: false
    t.string "task", null: false
    t.date "due_date", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["equipment_id", "due_date"], name: "idx_on_equipment_id_due_date_0ca8567ae5"
  end

  create_table "repair_records", force: :cascade do |t|
    t.integer "maintenance_ticket_id", null: false
    t.integer "technician_id", null: false
    t.text "description", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "title", null: false
    t.index ["maintenance_ticket_id"], name: "index_repair_records_on_maintenance_ticket_id"
    t.index ["technician_id"], name: "index_repair_records_on_technician_id"
  end

  create_table "ticket_review_events", force: :cascade do |t|
    t.integer "maintenance_ticket_id", null: false
    t.integer "actor_id", null: false
    t.string "event_type", null: false
    t.string "previous_status", null: false
    t.string "new_status", null: false
    t.text "reason"
    t.boolean "manager_override", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["actor_id"], name: "index_ticket_review_events_on_actor_id"
    t.index ["maintenance_ticket_id"], name: "index_ticket_review_events_on_maintenance_ticket_id"
  end

  create_table "users", force: :cascade do |t|
    t.string "email", default: "", null: false
    t.string "encrypted_password", default: "", null: false
    t.string "reset_password_token"
    t.datetime "reset_password_sent_at"
    t.datetime "remember_created_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "company_id"
    t.string "name"
    t.string "role", null: false
    t.index ["company_id"], name: "index_users_on_company_id"
    t.index ["email"], name: "index_users_on_email", unique: true
    t.index ["reset_password_token"], name: "index_users_on_reset_password_token", unique: true
    t.check_constraint "role IN ('admin', 'manager', 'technician', 'reporter')", name: "users_role_valid"
  end

  add_foreign_key "maintenance_tickets", "equipment"
  add_foreign_key "equipment_inspections", "equipment"
  add_foreign_key "equipment_inspections", "users", column: "inspector_id"
  add_foreign_key "maintenance_tickets", "users", column: "assigned_technician_id"
  add_foreign_key "maintenance_tickets", "users", column: "reporter_id"
  add_foreign_key "preventive_maintenance_schedules", "equipment"
  add_foreign_key "repair_records", "maintenance_tickets"
  add_foreign_key "repair_records", "users", column: "technician_id"
  add_foreign_key "ticket_review_events", "maintenance_tickets"
  add_foreign_key "ticket_review_events", "users", column: "actor_id"
  add_foreign_key "users", "companies"
end
