require "rails_helper"

RSpec.describe "Users", type: :request do
  let!(:company) do
    Company.create!(name: "Wayne Enterprises")
  end

  let(:manager) do
    User.create!(
      name: "Bruce Wayne",
      email: "bruce@example.com",
      password: "password123",
      password_confirmation: "password123",
      role: "manager",
      company: company
    )
  end

  let(:admin) do
    User.create!(
      name: "Alfred Pennyworth",
      email: "alfred@example.com",
      password: "password123",
      password_confirmation: "password123",
      role: "admin",
      company: company
    )
  end

  before do
    sign_in manager
  end

  describe "GET /users/new" do
    it "allows the manager to access create user page" do
        get new_user_path
        expect(response).to have_http_status(:success)
        expect(response.body).to include("Company Users")
        expect(Nokogiri::HTML(response.body)
          .at_css(".navbar-nav .nav-link[aria-current='page']").text)
          .to eq("Company Users")
    end

    it "displays the user creation form" do
        get new_user_path
        expect(response.body).to include("Create User")
        expect(response.body).to include("Name")
        expect(response.body).to include("Email")
        expect(response.body).to include("Password")
        expect(response.body).to include("Password confirmation")
        expect(response.body).to include("User Type")
        expect(response.body).to include("Technician", "Reporter")
        expect(response.body).not_to include(">Admin<", ">Manager<")
    end
  end

  describe "POST /users" do
    it "allows a manager to create a technician" do
      expect {
        post users_path, params: {
          user: {
            name: "Clark Kent",
            email: "clark@example.com",
            password: "password123",
            password_confirmation: "password123",
            role: "technician"
          }
        }
      }.to change(User, :count).by(1)

      technician = User.find_by(email: "clark@example.com")

      expect(technician.role).to eq("technician")
      expect(technician.company).to eq(company)
      expect(technician.valid_password?("password123")).to be(true)
    end

    it "allows a Manager to create a Reporter" do
      expect do
        post users_path, params: {
          user: {
            name: "Lois Lane",
            email: "lois-manager-created@example.com",
            password: "password123",
            password_confirmation: "password123",
            role: "reporter"
          }
        }
      end.to change(User, :count).by(1)

      reporter = User.find_by!(email: "lois-manager-created@example.com")
      expect(reporter.role).to eq("reporter")
      expect(reporter.company).to eq(company)
      expect(reporter.valid_password?("password123")).to be(true)
    end

    %w[admin manager].each do |role|
      it "prevents a manager from creating a #{role}" do
        expect do
          post users_path, params: {
            user: {
              name: "Unauthorized User",
              email: "unauthorized-#{role}@example.com",
              password: "password123",
              password_confirmation: "password123",
              role: role
            }
          }
        end.not_to change(User, :count)

        expect(response).to have_http_status(:forbidden)
      end
    end

    it "rejects invalid roles without creating an account" do
      sign_in admin

      expect do
        post users_path, params: {
          user: {
            name: "Invalid Role",
            email: "invalid-role@example.com",
            password: "password123",
            password_confirmation: "password123",
            role: "owner"
          }
        }
      end.not_to change(User, :count)

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Role is not included in the list")
    end

    it "rejects duplicate email addresses without creating a partial account" do
      expect do
        post users_path, params: {
          user: {
            name: "Duplicate User",
            email: manager.email,
            password: "password123",
            password_confirmation: "password123",
            role: "technician"
          }
        }
      end.not_to change(User, :count)

      expect(response).to have_http_status(:unprocessable_content)
    end

    User::ROLES.each do |role|
      it "allows an Admin to provision a #{role}" do
        sign_in admin

        expect do
          post users_path, params: {
            user: {
              name: "#{role.humanize} User",
              email: "#{role}@admin-provisioning.example.com",
              password: "password123",
              password_confirmation: "password123",
              role: role
            }
          }
        end.to change(User, :count).by(1)

        provisioned_user = User.find_by!(email: "#{role}@admin-provisioning.example.com")
        expect(provisioned_user.role).to eq(role)
        expect(provisioned_user.valid_password?("password123")).to be(true)
      end
    end

    %w[technician reporter].each do |role|
      it "denies a #{role} direct user provisioning requests" do
        user = User.create!(
          name: role.humanize,
          email: "#{role}-user-provisioning@example.com",
          password: "password123",
          role: role,
          company: company
        )
        sign_in user

        expect do
          post users_path, params: {
            user: {
              name: "Unauthorized Account",
              email: "unauthorized-#{role}-create@example.com",
              password: "password123",
              password_confirmation: "password123",
              role: "reporter"
            }
          }
        end.not_to change(User, :count)

        expect(response).to have_http_status(:forbidden)
      end
    end
  end

  describe "GET /manage_users" do
    let!(:technician) do
      User.create!(
        name: "Clark Kent",
        email: "clark@example.com",
        password: "password123",
        password_confirmation: "password123",
        role: "technician",
        company: company
      )
    end

    let!(:reporter) do
      User.create!(
        name: "Lois Lane",
        email: "lois@example.com",
        password: "password123",
        password_confirmation: "password123",
        role: "reporter",
        company: company
      )
    end

    it "allows the manager to access the list of users" do
      get manage_users_path

      expect(response).to have_http_status(:success)
    end

    it "displays users and their roles" do
      get manage_users_path

      expect(response.body).to include("Bruce Wayne")
      expect(response.body).to include("Clark Kent")
      expect(response.body).to include("Lois Lane")

      expect(response.body).to include("Manager")
      expect(response.body).to include("Technician")
      expect(response.body).to include("Reporter")
    end

    %w[technician reporter].each do |role|
      it "denies a #{role} direct request to the user list" do
        user = User.create!(
          name: role.humanize,
          email: "#{role}-user-list@example.com",
          password: "password123",
          role: role,
          company: company
        )
        sign_in user

        get manage_users_path

        expect(response).to have_http_status(:forbidden)
      end
    end

    it "allows Admins to see all roles and role-management controls" do
      sign_in admin
      User::ROLES.each_with_index do |role, index|
        User.create!(
          name: "#{role.humanize} #{index}",
          email: "#{role}-list-#{index}@example.com",
          password: "password123",
          role: role,
          company: company
        )
      end

      get manage_users_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Company Users")
      expect(response.body).to include("Change role", "Update role")
      User::ROLES.each { |role| expect(response.body).to include(role.humanize) }
    end
  end

  describe "PATCH /manage_users/:id/role" do
    it "allows an Admin to change a user's role" do
      sign_in admin
      target = User.create!(
        name: "Clark Kent",
        email: "role-change@example.com",
        password: "password123",
        role: "technician",
        company: company
      )

      patch role_user_path(target), params: { user: { role: "manager" } }

      expect(target.reload.role).to eq("manager")
      expect(response).to redirect_to(manage_users_path)
    end

    it "prevents a Manager from changing roles directly" do
      target = User.create!(
        name: "Clark Kent",
        email: "manager-role-change@example.com",
        password: "password123",
        role: "technician",
        company: company
      )

      patch role_user_path(target), params: { user: { role: "admin" } }

      expect(response).to have_http_status(:forbidden)
      expect(target.reload.role).to eq("technician")
    end

    it "prevents the last Admin from demoting themselves" do
      sign_in admin

      patch role_user_path(admin), params: { user: { role: "manager" } }

      expect(admin.reload.role).to eq("admin")
      expect(response).to redirect_to(manage_users_path)
      expect(flash[:alert]).to include("The last Admin cannot be demoted or removed.")
    end

    it "prevents role changes to users in another company" do
      sign_in admin
      other_company = Company.create!(name: "Other company")
      target = User.create!(
        name: "Other User",
        email: "other-company-role-change@example.com",
        password: "password123",
        role: "technician",
        company: other_company
      )

      patch role_user_path(target), params: { user: { role: "reporter" } }

      expect(response).to have_http_status(:not_found)
      expect(target.reload.role).to eq("technician")
    end
  end

  describe "unauthenticated requests" do
    before { sign_out manager }

    it "requires sign-in to view the user list" do
      get manage_users_path

      expect(response).to redirect_to(new_user_session_path)
    end

    it "requires sign-in to create a user" do
      expect do
        post users_path, params: {
          user: {
            name: "Anonymous User",
            email: "anonymous-user@example.com",
            password: "password123",
            password_confirmation: "password123",
            role: "admin"
          }
        }
      end.not_to change(User, :count)

      expect(response).to redirect_to(new_user_session_path)
    end
  end
end
