# This file should ensure the existence of records required to run the application in every environment (production,
# development, test). The code here should be idempotent so that it can be executed at any point in every environment.
# The data can then be loaded with the bin/rails db:seed command (or created alongside the database with db:setup).
#
# Example:
#
#   ["Action", "Comedy", "Drama", "Horror"].each do |genre_name|
#     MovieGenre.find_or_create_by!(name: genre_name)
#   end

# db/seeds.rb

puts "Seeding FixTrack database..."

# --------------------------------------------------
# 1. Company
# --------------------------------------------------

company = Company.find_or_create_by!(name: "Acme Manufacturing")

# --------------------------------------------------
# 2. Users
# --------------------------------------------------

def create_seed_user(company:, name:, email:, role:)
  user = User.find_or_initialize_by(email: email)

  user.assign_attributes(
    name: name,
    role: role,
    company: company,
    password: "Password123!",
    password_confirmation: "Password123!"
  )

  user.save!
  user
end

manager = create_seed_user(
  company: company,
  name: "Alex Manager",
  email: "manager@fixtrack.test",
  role: "manager"
)

technician_one = create_seed_user(
  company: company,
  name: "John Technician",
  email: "john@fixtrack.test",
  role: "technician"
)

technician_two = create_seed_user(
  company: company,
  name: "Sarah Technician",
  email: "sarah@fixtrack.test",
  role: "technician"
)

reporter_one = create_seed_user(
  company: company,
  name: "Mike Reporter",
  email: "mike@fixtrack.test",
  role: "reporter"
)

reporter_two = create_seed_user(
  company: company,
  name: "Emily Reporter",
  email: "emily@fixtrack.test",
  role: "reporter"
)

# --------------------------------------------------
# 3. Equipment
# --------------------------------------------------

equipment_data = [
  {
    name: "Industrial CNC Machine",
    asset_identifier: "CNC-001",
    description: "Computer-controlled manufacturing machine.",
    location: "Factory Floor A",
    status: "Available",
    manufacture_date: Date.new(2022, 5, 10),
    specifications: "220V, 3-axis CNC machine"
  },
  {
    name: "Hydraulic Press",
    asset_identifier: "PRESS-001",
    description: "Industrial hydraulic pressing equipment.",
    location: "Factory Floor B",
    status: "Under Maintenance",
    manufacture_date: Date.new(2021, 8, 15),
    specifications: "100-ton hydraulic press"
  },
  {
    name: "Air Compressor",
    asset_identifier: "COMP-001",
    description: "Compressed air supply system.",
    location: "Utility Room",
    status: "Available",
    manufacture_date: Date.new(2023, 2, 20),
    specifications: "60-gallon, 5 HP"
  },
  {
    name: "Conveyor Belt",
    asset_identifier: "CONV-001",
    description: "Material transportation conveyor.",
    location: "Factory Floor C",
    status: "Out of Service",
    manufacture_date: Date.new(2020, 11, 5),
    specifications: "20-meter industrial conveyor"
  },
  {
    name: "Industrial Generator",
    asset_identifier: "GEN-001",
    description: "Backup electrical generator.",
    location: "Power Room",
    status: "Available",
    manufacture_date: Date.new(2024, 1, 12),
    specifications: "150 kW diesel generator"
  }
]

equipment_records = equipment_data.map do |attributes|
  equipment = Equipment.find_or_initialize_by(
    asset_identifier: attributes[:asset_identifier]
  )

  equipment.assign_attributes(attributes)
  equipment.save!
  equipment
end

# --------------------------------------------------
# 4. Maintenance Tickets
# --------------------------------------------------

ticket_data = [
  {
    title: "CNC machine making unusual noise",
    description: "The machine produces a loud grinding noise during operation.",
    priority: "high",
    status: "submitted",
    equipment: equipment_records[0],
    reporter: reporter_one,
    assigned_technician: nil
  },
  {
    title: "Hydraulic press losing pressure",
    description: "The press cannot maintain consistent hydraulic pressure.",
    priority: "high",
    status: "assigned",
    equipment: equipment_records[1],
    reporter: reporter_two,
    assigned_technician: technician_one
  },
  {
    title: "Compressor needs inspection",
    description: "The compressor requires a routine inspection.",
    priority: "low",
    status: "in_progress",
    equipment: equipment_records[2],
    reporter: reporter_one,
    assigned_technician: technician_two
  },
  {
    title: "Conveyor belt stopped working",
    description: "The conveyor belt suddenly stopped during production.",
    priority: "high",
    status: "rejected",
    equipment: equipment_records[3],
    reporter: reporter_two,
    assigned_technician: nil
  },
  {
    title: "Generator inspection completed",
    description: "The generator passed its maintenance inspection.",
    priority: "medium",
    status: "closed",
    equipment: equipment_records[4],
    reporter: reporter_one,
    assigned_technician: technician_one
  }
]

ticket_data.each do |attributes|
  ticket = MaintenanceTicket.find_or_initialize_by(
    title: attributes[:title],
    equipment: attributes[:equipment],
    reporter: attributes[:reporter]
  )

  ticket.assign_attributes(attributes)
  ticket.save!
end

puts "FixTrack seed data created successfully!"
puts "Company: #{company.name}"
puts "Users: #{User.count}"
puts "Equipment: #{Equipment.count}"
puts "Maintenance tickets: #{MaintenanceTicket.count}"
