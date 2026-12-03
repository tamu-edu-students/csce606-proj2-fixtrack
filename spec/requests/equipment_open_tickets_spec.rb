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

  it "shows repair counts and expands rows and all repairs without JavaScript" do
    technician = User.create!(
      name: "Repair Technician",
      email: "repair-technician-equipment@example.test",
      password: "Equipment-test-123!",
      role: "technician",
      company: company
    )
    open_ticket = ticket_for(equipment, title: "Open repair", status: "in_progress")
    open_ticket.update!(assigned_technician: technician)
    ticket_for(equipment, title: "Open ticket without repairs", status: "submitted")
    closed_ticket = ticket_for(equipment, title: "Closed repair", status: "closed")
    rejected_ticket = ticket_for(equipment, title: "Rejected repair", status: "rejected")
    [ open_ticket, closed_ticket, rejected_ticket ].each do |ticket|
      2.times do |index|
        ticket.repair_records.create!(
          technician: technician,
          title: "Repair #{index + 1}",
          description: "Repair notes."
        )
      end
    end
    sign_in user

    get equipment_path(equipment)

    expect(response).to have_http_status(:ok)
    html = Nokogiri::HTML(response.body)
    open_table = html.at_css("#open-maintenance-ticket-table")
    closed_table = html.at_css("#closed-maintenance-tickets")
    rejected_table = html.at_css("#rejected-maintenance-tickets")
    expect(open_table.at_css("tbody details summary").text).to eq("2 repairs")
    open_repair_row = open_table.css("tbody tr").find { |row| row.text.include?("Open repair") }
    expect(open_repair_row.at_css("td:nth-child(5)").text).to eq(technician.name)
    open_no_repairs_row = open_table.css("tbody tr").find { |row| row.text.include?("Open ticket without repairs") }
    expect(open_no_repairs_row.at_css("details")).to be_nil
    expect(open_no_repairs_row.at_css(".equipment-ticket-history__empty-repairs").text).to eq("No repairs")
    expect(closed_table.at_css("tbody details summary").text).to eq("2 repairs")
    expect(rejected_table.at_css("tbody details summary").text).to eq("2 repairs")
    expect(open_table.at_css("thead").text).to include("Assigned Technician")
    expect(closed_table.at_css("thead").text).to include("Assigned Technician")
    expect(rejected_table.at_css("thead").text).to include("Assigned Technician")
    expect(html.css("tbody details[open]")).to be_empty
    expect(html.css(".equipment-ticket-history__repair-toggle").map(&:text))
      .to eq([ "Expand all repairs", "Expand all repairs", "Expand all repairs" ])

    get equipment_path(equipment, expand_open_repairs: "true")
    html = Nokogiri::HTML(response.body)
    expect(html.css("#open-maintenance-ticket-table tbody details[open]").size).to eq(1)
    expect(html.css("#closed-maintenance-tickets tbody details[open]")).to be_empty
    expect(html.css("#rejected-maintenance-tickets tbody details[open]")).to be_empty
    expect(html.at_css("#open-maintenance-tickets .equipment-ticket-history__repair-toggle").text)
      .to eq("Collapse all repairs")

    get equipment_path(equipment, expand_closed_repairs: "true")
    html = Nokogiri::HTML(response.body)
    expect(html.css("#closed-maintenance-tickets tbody details[open]").size).to eq(1)
    expect(html.css("#open-maintenance-ticket-table tbody details[open]")).to be_empty
    expect(html.css("#rejected-maintenance-tickets tbody details[open]")).to be_empty

    get equipment_path(equipment, expand_rejected_repairs: "true")
    html = Nokogiri::HTML(response.body)
    expect(html.css("#rejected-maintenance-tickets tbody details[open]").size).to eq(1)
    expect(html.css("#open-maintenance-ticket-table tbody details[open]")).to be_empty
    expect(html.css("#closed-maintenance-tickets tbody details[open]")).to be_empty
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
