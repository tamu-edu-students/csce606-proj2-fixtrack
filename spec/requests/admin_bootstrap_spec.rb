require "rails_helper"

RSpec.describe "Admin bootstrap", type: :request do
  let(:seed_file) { Rails.root.join("db/seeds.rb") }

  around do |example|
    keys = %w[FIXTRACK_ADMIN_EMAIL FIXTRACK_ADMIN_PASSWORD FIXTRACK_ADMIN_COMPANY FIXTRACK_ADMIN_NAME]
    original_values = keys.to_h { |key| [ key, ENV[key] ] }

    ENV["FIXTRACK_ADMIN_EMAIL"] = "bootstrap-admin@example.com"
    ENV["FIXTRACK_ADMIN_PASSWORD"] = "bootstrap-password-123"
    ENV["FIXTRACK_ADMIN_COMPANY"] = "Bootstrap Company"
    ENV["FIXTRACK_ADMIN_NAME"] = "Bootstrap Admin"

    example.run
  ensure
    original_values.each do |key, value|
      value.nil? ? ENV.delete(key) : ENV[key] = value
    end
  end

  it "creates an Admin that can authenticate and belongs to a company" do
    expect { load seed_file }.to change(User, :count).by(1)

    admin = User.find_by!(email: "bootstrap-admin@example.com")
    expect(admin).to be_admin
    expect(admin.valid_password?("bootstrap-password-123")).to be(true)
    expect(admin.company.name).to eq("Bootstrap Company")

    post user_session_path, params: {
      user: { email: admin.email, password: "bootstrap-password-123" }
    }

    expect(response).to redirect_to(root_path)
    follow_redirect!
    expect(response.body).to include("Signed in as", "Bootstrap Admin", "(Admin)")
  end

  it "is idempotent and does not reset an existing Admin's password" do
    load seed_file
    admin = User.find_by!(email: "bootstrap-admin@example.com")
    admin.update!(password: "existing-password-123")
    ENV["FIXTRACK_ADMIN_PASSWORD"] = "new-password-123"

    expect { load seed_file }.not_to change(User, :count)
    expect(admin.reload.valid_password?("existing-password-123")).to be(true)
  end

  it "requires a configured email and password when no Admin exists" do
    ENV.delete("FIXTRACK_ADMIN_EMAIL")
    ENV.delete("FIXTRACK_ADMIN_PASSWORD")

    expect { load seed_file }.to raise_error(ArgumentError, /FIXTRACK_ADMIN_EMAIL/)
    expect(User.where(role: "admin")).to be_empty
  end

  it "rejects a bootstrap password shorter than Devise's minimum" do
    ENV["FIXTRACK_ADMIN_PASSWORD"] = "short"

    expect { load seed_file }.to raise_error(ArgumentError, /at least 6 characters/)
    expect(User.where(role: "admin")).to be_empty
  end

  it "does not silently promote an existing non-Admin account" do
    company = Company.create!(name: "Existing account company")
    user = User.create!(
      name: "Existing Reporter",
      email: "bootstrap-admin@example.com",
      password: "existing-password-123",
      role: "reporter",
      company: company
    )

    expect { load seed_file }.to raise_error(ArgumentError, /already belongs/)
    expect(user.reload).to be_reporter
    expect(User.where(role: "admin")).to be_empty
  end
end
