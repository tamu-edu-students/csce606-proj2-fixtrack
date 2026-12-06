require "rails_helper"

RSpec.describe "Equipment actions", type: :request do
  include Devise::Test::IntegrationHelpers

  let(:company) { Company.create!(name: "Equipment actions company") }
  let(:user) { User.create!(name: "Actions user", email: "actions@example.test", password: "Equipment-test-123!", role: role, company: company) }
  let!(:equipment) { Equipment.create!(name: "Forklift", asset_identifier: "FL-001", location: "Warehouse", status: "Available", model_number: "M-1", serial_number: "SN-1", equipment_year: 2020) }

  %w[admin manager].each do |authorized_role|
    context "as #{authorized_role}" do
      let(:role) { authorized_role }

      it "shows management controls and allows creating equipment" do
        sign_in user
        get equipment_index_path
        expect(response.body).to include("Add equipment", "Edit equipment", "Delete equipment", "Lock — Do not operate")
        post equipment_index_path, params: { equipment: { name: "Crane", asset_identifier: "CR-001", location: "Bay", status: "Available", model_number: "M-2", serial_number: "SN-2", equipment_year: 2020 } }
        expect(response).to have_http_status(:redirect)
        expect(Equipment.exists?(asset_identifier: "CR-001")).to be true
      end

      it "locks without deleting history and allows an explicit status update to release it" do
        sign_in user
        patch lock_equipment_path(equipment), params: { equipment: { name: "Unwanted change" } }
        expect(response).to have_http_status(:see_other)
        expect(equipment.reload.status).to eq("Out of Service")
        expect(equipment.name).to eq("Forklift")
        get equipment_path(equipment)
        expect(response.body).to include("Do not operate this equipment.")
        patch equipment_path(equipment), params: { equipment: { status: "Available" } }
        expect(equipment.reload.status).to eq("Available")
      end

      it "requires the existing confirmation page before offering deletion" do
        sign_in user
        get confirm_destroy_equipment_path(equipment)
        expect(response.body).to include("Confirm removal", "This action cannot be undone.")
      end
    end
  end

  %w[technician reporter].each do |unauthorized_role|
    context "as #{unauthorized_role}" do
      let(:role) { unauthorized_role }

      it "hides management controls and rejects locking" do
        sign_in user
        get equipment_index_path
        expect(response.body).not_to include("Add equipment", "Edit equipment", "Delete equipment", "Lock — Do not operate")
        patch lock_equipment_path(equipment)
        expect(response).to have_http_status(:forbidden)
        expect(equipment.reload.status).to eq("Available")
      end
    end
  end

  it "redirects anonymous lock requests to sign in" do
    patch lock_equipment_path(equipment)
    expect(response).to redirect_to(new_user_session_path)
    expect(equipment.reload.status).to eq("Available")
  end
end
