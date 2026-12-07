require "rails_helper"

RSpec.describe "Manager preventive maintenance page", type: :request do
  include Devise::Test::IntegrationHelpers
  let(:company) { Company.create!(name: "PM company") }
  let!(:equipment) { Equipment.create!(name: "Unit", asset_identifier: "PM-SIMPLE", location: "Bay", status: "Available") }

  %w[admin manager].each do |role|
    it "shows only scheduling inputs for #{role} and creates an actual schedule" do
      user = User.create!(name: "Scheduler", email: "#{role}@pm.test", password: "Equipment-test-123!", role: role, company: company)
      sign_in user
      get equipment_preventive_maintenance_schedules_path(equipment)
      html = Nokogiri::HTML(response.body)
      expect(html.at_css("input[name='preventive_maintenance_schedule[task]']")).to be_present
      expect(html.at_css("input[name='preventive_maintenance_schedule[due_date]']")).to be_present
      expect(html.css("input[type='radio']")).to be_empty
      expect(response.body).not_to include("Save inspection", "Findings / follow-up notes", "Mileage / counter", "Inspection history")
      expect do
        post equipment_preventive_maintenance_schedules_path(equipment), params: { preventive_maintenance_schedule: { task: "Next routine PM", due_date: Date.tomorrow.iso8601 } }
      end.to change(PreventiveMaintenanceSchedule, :count).by(1)
      expect(response).to have_http_status(:see_other)
      expect(EquipmentInspection.count).to eq(0)
    end
  end
end
