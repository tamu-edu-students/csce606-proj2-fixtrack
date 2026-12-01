require "rails_helper"

RSpec.describe "Equipment open tickets", type: :request do
  include Devise::Test::IntegrationHelpers

  let(:company) { Company.create!(name: "Equipment tickets company") }
  let(:user) { User.create!(name: "Reporter", email: "equipment-tickets@example.test", password: "Equipment-test-123!", role: "reporter", company: company) }
  let(:equipment) { Equipment.create!(name: "Oscilloscope", asset_identifier: "LAB-019", location: "Lab A", status: "Available") }

  def ticket_for(item, title:, status: "submitted")
    MaintenanceTicket.create!(equipment: item, reporter: user, title: title,
      description: "Equipment needs attention", priority: "high", status: status)
  end

  %w[manager technician reporter].each do |role|
    it "lets an authenticated #{role} view the selected equipment's open tickets" do
      user.update!(role: role)
      ticket_for(equipment, title: "Display flickers")
      sign_in user

      get equipment_path(equipment)

      expect(response).to have_http_status(:ok)
      open_tickets = Nokogiri::HTML(response.body).at_css("#open-maintenance-tickets")
      expect(open_tickets.text).to include("Display flickers", "High", "Submitted")
    end
  end

  it "includes every current outstanding status and excludes rejected, closed, and other equipment tickets" do
    %w[submitted assigned in_progress ready_for_verification].each do |status|
      ticket_for(equipment, title: "Problem #{status}", status: status)
    end
    ticket_for(equipment, title: "Rejected report", status: "rejected")
    ticket_for(equipment, title: "Completed repair", status: "closed")
    other = Equipment.create!(name: "Printer", asset_identifier: "OTHER-019", location: "Office", status: "Available")
    ticket_for(other, title: "Unrelated printer problem")
    sign_in user

    get equipment_path(equipment)
    html = Nokogiri::HTML(response.body)
    open_tickets = html.at_css("#open-maintenance-tickets")

    expect(open_tickets.text).to include(
      "Problem submitted", "Problem assigned", "Problem in_progress",
      "Problem ready_for_verification", "In progress", "Ready for verification"
    )
    expect(open_tickets.text).not_to include("Rejected report", "Completed repair")
    expect(html.at_css("#rejected-maintenance-tickets").text).to include("Rejected report")
    expect(html.at_css("#closed-maintenance-tickets").text).to include("Completed repair")
    expect(response.body).not_to include("Unrelated printer problem")
  end

  it "links reporters to history tickets reported by other users" do
    other_reporter = User.create!(
      name: "Other Reporter",
      email: "other-equipment-reporter@example.test",
      password: "Equipment-test-123!",
      role: "reporter",
      company: company
    )
    ticket = MaintenanceTicket.create!(
      equipment: equipment,
      reporter: other_reporter,
      title: "Another reporter's closed ticket",
      description: "Equipment needs attention",
      priority: "high",
      status: "closed"
    )
    sign_in user

    get equipment_path(equipment)

    history = Nokogiri::HTML(response.body).at_css("#closed-maintenance-tickets")
    expect(history.text).to include("Another reporter's closed ticket")
    expect(history.css("a").map { |link| link["href"] }).to include(maintenance_ticket_path(ticket))

    get maintenance_ticket_path(ticket)

    expect(response).to have_http_status(:ok)
    expect(Nokogiri::HTML(response.body).text).to include("Another reporter's closed ticket")
  end

  it "shows a clear empty state with a reporting link" do
    sign_in user
    get equipment_path(equipment)

    expect(response.body).to include("No open tickets for this equipment.")
    expect(response.body).to include(new_maintenance_ticket_path(equipment_id: equipment.id))
  end

  it "allows an urgent report even when an open ticket already exists" do
    ticket_for(equipment, title: "Existing problem")
    sign_in user

    get new_maintenance_ticket_path(equipment_id: equipment.id)

    expect(response).to have_http_status(:ok)
    expect(response.body).to match(/selected="selected" value="#{equipment.id}"/)
    expect do
      post maintenance_tickets_path, params: { maintenance_ticket: {
        equipment_id: equipment.id, title: "Urgent smoke issue", description: "Smoke visible", priority: "high"
      } }
    end.to change(MaintenanceTicket, :count).by(1)
    expect(MaintenanceTicket.last).to have_attributes(equipment_id: equipment.id, reporter_id: user.id, priority: "high")
  end

  it "redirects anonymous visitors without exposing tickets" do
    ticket_for(equipment, title: "Protected problem")
    get equipment_path(equipment)

    expect(response).to redirect_to(new_user_session_path)
    expect(response.body).not_to include("Protected problem")
  end

  it "returns not found for missing equipment" do
    sign_in user
    get equipment_path(id: 0)

    expect(response).to have_http_status(:not_found)
    expect(response.body).to include("Equipment not found.")
  end
end
