# This file should ensure the existence of records required to run the application in every environment (production,
# development, test). The code here should be idempotent so that it can be executed at any point in every environment.
# The data can then be loaded with the bin/rails db:seed command (or created alongside the database with db:setup).
#
if User.where(role: "admin").exists?
  puts "An Admin account already exists; skipping bootstrap."
else
  email = ENV["FIXTRACK_ADMIN_EMAIL"].to_s.strip.downcase
  password = ENV["FIXTRACK_ADMIN_PASSWORD"].to_s

  raise ArgumentError, "Set FIXTRACK_ADMIN_EMAIL before running db:seed." if email.blank?
  raise ArgumentError, "Set FIXTRACK_ADMIN_PASSWORD before running db:seed." if password.blank?
  if password.length < Devise.password_length.min
    raise ArgumentError,
          "FIXTRACK_ADMIN_PASSWORD must be at least #{Devise.password_length.min} characters."
  end

  if User.exists?(email: email)
    raise ArgumentError, "FIXTRACK_ADMIN_EMAIL already belongs to a non-Admin account."
  end

  company_name = ENV.fetch("FIXTRACK_ADMIN_COMPANY", "FixTrack").strip
  admin_name = ENV.fetch("FIXTRACK_ADMIN_NAME", "FixTrack Administrator").strip
  company = Company.find_or_create_by!(name: company_name)
  admin = User.create!(
    name: admin_name,
    email: email,
    password: password,
    role: "admin",
    company: company
  )

  puts "Bootstrapped Admin account #{admin.email}."
end
