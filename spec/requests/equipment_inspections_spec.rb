require "rails_helper"

RSpec.describe "Equipment preventive inspections", type: :request do
  include Devise::Test::IntegrationHelpers
  let(:company) { Company.create!(name: "Inspection company") }
  let(:user) { User.create!(name: "Inspector", email: "inspector@example.test", password: "Equipment-test-123!", role: "manager", company: company) }
  let!(:equipment) { Equipment.create!(name: "Shuttle", asset_identifier: "INSP-1", location: "Bay", status: "Available") }
  let(:ratings) { EquipmentInspection::ITEMS.keys.index_with { "good" } }
  before { sign_in user }

  it "offers all choices without preselecting ratings and keeps scheduled work visible" do
    get equipment_preventive_maintenance_schedules_path(equipment)
    html = Nokogiri::HTML(response.body)
    expect(html.css(".inspection-item").length).to eq(EquipmentInspection::ITEMS.length)
    expect(html.css(".inspection-item input[checked]")).to be_empty
    expect(html.css(".inspection-item input[type=radio]").length).to eq(EquipmentInspection::ITEMS.length * 4)
    expect(response.body).to include("Scheduled work", "Not applicable", "Urgent work required")
  end

  %w[admin manager technician].each do |role|
    it "allows #{role} to save ratings, including N/A, with a server-owned inspector" do
      user.update!(role: role)
      expect do
        post equipment_equipment_inspections_path(equipment), params: { equipment_inspection: { ratings: ratings.merge("interior" => "na"), notes: "Routine inspection", inspector_id: 999, equipment_id: 999 } }
      end.to change(EquipmentInspection, :count).by(1)
      expect(response).to have_http_status(:see_other)
      saved = EquipmentInspection.last
      expect(saved.inspector).to eq(user)
      expect(saved.equipment).to eq(equipment)
      expect(saved.ratings["interior"]).to eq("na")
      get equipment_preventive_maintenance_schedules_path(equipment)
      expect(response.body).to include("Routine inspection", "Inspector", "Not applicable")
    end
  end

  it "requires every rating and preserves entered values after validation errors" do
    expect do
      post equipment_equipment_inspections_path(equipment), params: { equipment_inspection: { ratings: ratings.except("exterior"), notes: "Keep this note" } }
    end.not_to change(EquipmentInspection, :count)
    expect(response).to have_http_status(:unprocessable_content)
    expect(response.body).to include("Keep this note", "one valid choice")
    expect(Nokogiri::HTML(response.body).css(".inspection-item input[checked]").length).to eq(ratings.length - 1)
  end

  it "requires notes for attention or urgent findings and does not silently change operational status" do
    %w[attention urgent].each do |rating|
      post equipment_equipment_inspections_path(equipment), params: { equipment_inspection: { ratings: ratings.merge("brakes" => rating) } }
      expect(response).to have_http_status(:unprocessable_content)
    end
    post equipment_equipment_inspections_path(equipment), params: { equipment_inspection: { ratings: ratings.merge("brakes" => "urgent"), notes: "Escalated brake finding to site contact." } }
    expect(EquipmentInspection.last).to be_urgent
    expect(equipment.reload.status).to eq("Available")
    get equipment_preventive_maintenance_schedules_path(equipment)
    expect(response.body).to include("URGENT FINDINGS")
  end

  it "rejects invented rating values" do
    post equipment_equipment_inspections_path(equipment), params: { equipment_inspection: { ratings: ratings.merge("horn" => "passed") } }
    expect(response).to have_http_status(:unprocessable_content)
    expect(EquipmentInspection.count).to eq(0)
  end

  it "allows reporters to read history but not submit inspections" do
    user.update!(role: "reporter")
    get equipment_preventive_maintenance_schedules_path(equipment)
    expect(response.body).not_to include('value="Save inspection"')
    post equipment_equipment_inspections_path(equipment), params: { equipment_inspection: { ratings: ratings } }
    expect(response).to have_http_status(:forbidden)
    expect(EquipmentInspection.count).to eq(0)
  end

  it "requires sign-in" do
    sign_out user
    post equipment_equipment_inspections_path(equipment), params: { equipment_inspection: { ratings: ratings } }
    expect(response).to redirect_to(new_user_session_path)
  end

  it "keeps histories scoped to their equipment and escapes notes" do
    other = Equipment.create!(name: "Other", asset_identifier: "INSP-2", location: "Bay", status: "Available")
    other.equipment_inspections.create!(inspector: user, ratings: ratings, notes: "Other equipment finding")
    equipment.equipment_inspections.create!(inspector: user, ratings: ratings, notes: "<script>alert(1)</script>")
    get equipment_preventive_maintenance_schedules_path(equipment)
    expect(response.body).not_to include("Other equipment finding", "<script>alert(1)</script>")
    expect(response.body).to include("&lt;script&gt;")
    expect(equipment.destroy).to be false
  end
end
