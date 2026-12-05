
require "rails_helper"

RSpec.describe "View submitted tickets", type: :request do
  let!(:company) do
    Company.create!(name: "Submitted Tickets Test Company")
  end

  let!(:reporter) do
    User.create!(
      name: "Jamie Reporter",
      email: "jamie-submitted@example.com",
      password: "password",
      role: "reporter",
      company: company
    )
  end

  let!(:other_reporter) do
    User.create!(
      name: "Other Reporter",
      email: "other-submitted@example.com",
      password: "password",
      role: "reporter",
      company: company
    )
  end

  let!(:technician) do
    User.create!(
      name: "Alex Technician",
      email: "alex-submitted@example.com",
      password: "password",
      role: "technician",
      company: company
    )
  end

  let!(:equipment) do
    Equipment.create!(
      name: "Water Pump",
      asset_identifier: "PUMP-SUBMITTED-01",
      location: "Building A",
      status: "Available"
    )
  end

  def create_ticket(title:, reporter:, assigned_technician: nil, status: "submitted",
                    priority: "medium", equipment_item: nil, created_at: nil)
    MaintenanceTicket.create!(
      title: title,
      description: "Equipment requires maintenance",
      priority: priority,
      status: status,
      equipment: equipment_item || equipment,
      reporter: reporter,
      assigned_technician: assigned_technician,
      created_at: created_at
    )
  end

  describe "GET /issues" do
    before { sign_in reporter }

    it "shows only tickets submitted by the signed-in reporter" do
      create_ticket(title: "My Water Pump Issue", reporter: reporter)
      create_ticket(
        title: "Someone Else's Issue",
        reporter: other_reporter
      )

      get maintenance_tickets_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("My Water Pump Issue")
      expect(response.body).not_to include("Someone Else's Issue")
      expect(Nokogiri::HTML(response.body)
        .at_css(".navbar-nav .nav-link[aria-current='page']").text)
        .to eq("Maintenance Tickets")
    end

    it "marks Report a problem as the current tab on the report form" do
      get new_maintenance_ticket_path

      expect(response).to have_http_status(:ok)
      active_tab = Nokogiri::HTML(response.body)
        .at_css(".navbar-nav .nav-link[aria-current='page']")
      expect(active_tab.text).to eq("Report a problem")
    end

    it "shows equipment, title, priority, status, and assignee" do
      ticket = create_ticket(
        title: "Pump Needs Repair",
        reporter: reporter,
        assigned_technician: technician
      )

      get maintenance_tickets_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Pump Needs Repair")
      expect(response.body).to include("Water Pump")
      expect(response.body).to include("Medium")
      expect(response.body).to include("Submitted")
      expect(response.body).to include("Alex Technician")

      html = Nokogiri::HTML(response.body)
      expect(html.css("thead th").map { |header| header.text.gsub(/[↑↓]/, "").strip })
        .to eq([ "Ticket ID / Title", "Equipment", "Reporter", "Priority", "Status", "Assignee", "Reported" ])
      expect(html.at_css(".maintenance-ticket-list__ticket-id").text).to eq("##{ticket.id}")
      expect(html.at_css(".maintenance-ticket-list__ticket-link").text).to include("Pump Needs Repair")
      expect(html.at_css(".maintenance-ticket-list__asset-id").text).to eq("PUMP-SUBMITTED-01")
      expect(html.at_css(".maintenance-ticket-list__badge--medium").text).to eq("Medium")
      expect(html.at_css(".maintenance-ticket-list__badge--status").text).to eq("Submitted")
      expect(html.at_css("tbody time")["datetime"]).to eq(ticket.created_at.to_date.iso8601)
      expect(html.at_css("tbody time").text).to eq(ticket.created_at.to_date.strftime("%b %-d, %Y"))
    end

    it "shows Unassigned when no technician is assigned" do
      create_ticket(
        title: "Unassigned Pump Issue",
        reporter: reporter
      )

      get maintenance_tickets_path

      expect(response.body).to include("Unassigned")
    end

    it "shows an empty-state message when the reporter has no tickets" do
      get maintenance_tickets_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("No issues have been reported.")
    end

    it "provides a link to the ticket detail page" do
      ticket = create_ticket(
        title: "View My Ticket",
        reporter: reporter
      )

      get maintenance_tickets_path

      expect(response.body).to include(
        maintenance_ticket_path(ticket)
      )
    end

    it "sorts tickets by assigned technician name with unassigned tickets last" do
      zane = User.create!(
        name: "Zane Technician",
        email: "zane-submitted@example.com",
        password: "password",
        role: "technician",
        company: company
      )
      create_ticket(
        title: "Zane's Ticket",
        reporter: reporter,
        assigned_technician: zane
      )
      create_ticket(
        title: "Unassigned Ticket",
        reporter: reporter
      )
      create_ticket(
        title: "Alex's Ticket",
        reporter: reporter,
        assigned_technician: technician
      )

      get maintenance_tickets_path, params: { sort: "assigned_to", direction: "asc" }

      titles = Nokogiri::HTML(response.body).css("tbody tr").map { |row| row.at_css("td").text.strip }
      expect(titles).to eq([ "Alex's Ticket", "Zane's Ticket", "Unassigned Ticket" ])
      expect(Nokogiri::HTML(response.body).at_css("th[aria-sort='ascending'] a").text).to include("Assigned to")
    end

    it "sorts tickets by status and provides a link to reverse the sort" do
      create_ticket(title: "Submitted Ticket", reporter: reporter, status: "submitted")
      create_ticket(title: "Ready Ticket", reporter: reporter, status: "ready_for_verification")
      create_ticket(title: "Closed Ticket", reporter: reporter, status: "closed")
      create_ticket(title: "Assigned Ticket", reporter: reporter, status: "assigned")

      get maintenance_tickets_path,
          params: { sort: "status", direction: "asc", status_filter: "all" }

      html = Nokogiri::HTML(response.body)
      titles = html.css("tbody tr").map { |row| row.at_css("td").text.strip }
      expect(titles).to eq([ "Assigned Ticket", "Closed Ticket", "Ready Ticket", "Submitted Ticket" ])
      expect(html.at_css("th[aria-sort='ascending'] a")["href"]).to include("sort=status", "direction=desc")
    end

    it "hides closed tickets by default" do
      create_ticket(title: "Open Ticket", reporter: reporter)
      create_ticket(title: "Closed Ticket", reporter: reporter, status: "closed")

      get maintenance_tickets_path

      expect(response.body).to include("Open Ticket")
      expect(response.body).not_to include("Closed Ticket")
    end

    it "filters to a selected status, including closed tickets" do
      create_ticket(title: "Open Ticket", reporter: reporter)
      create_ticket(title: "Closed Ticket", reporter: reporter, status: "closed")

      get maintenance_tickets_path, params: { status_filter: "closed" }

      expect(response.body).to include("Closed Ticket")
      expect(response.body).not_to include("Open Ticket")
    end

    it "sorts tickets by equipment name" do
      air_compressor = Equipment.create!(
        name: "Air Compressor",
        asset_identifier: "AIR-SORT-01",
        location: "Building B",
        status: "Available"
      )
      create_ticket(title: "Water Pump Ticket", reporter: reporter)
      create_ticket(
        title: "Air Compressor Ticket",
        reporter: reporter,
        equipment_item: air_compressor
      )

      get maintenance_tickets_path, params: { sort: "equipment", direction: "asc" }

      titles = Nokogiri::HTML(response.body).css("tbody tr").map { |row| row.at_css("td").text.strip }
      expect(titles).to eq([ "Air Compressor Ticket", "Water Pump Ticket" ])
    end

    it "sorts tickets by reported date and links to the reverse order" do
      older_ticket = create_ticket(
        title: "Older Ticket",
        reporter: reporter,
        created_at: Time.zone.local(2025, 1, 1, 12)
      )
      newer_ticket = create_ticket(
        title: "Newer Ticket",
        reporter: reporter,
        created_at: Time.zone.local(2025, 1, 2, 12)
      )

      get maintenance_tickets_path, params: { sort: "date_reported", direction: "asc" }

      html = Nokogiri::HTML(response.body)
      titles = html.css("tbody tr").map { |row| row.at_css("td").text.strip }
      expect(titles).to eq([ "Older Ticket", "Newer Ticket" ])
      expect(html.at_css("tbody time").text).to eq(older_ticket.created_at.to_date.to_fs(:long))
      expect(html.at_css("th[aria-sort='ascending'] a")["href"])
        .to include("sort=date_reported", "direction=desc")
      expect(newer_ticket.created_at.to_date).to be > older_ticket.created_at.to_date
    end

    it "sorts tickets by priority from highest to lowest" do
      create_ticket(title: "Low Priority Ticket", reporter: reporter, priority: "low")
      create_ticket(title: "Medium Priority Ticket", reporter: reporter, priority: "medium")
      create_ticket(title: "High Priority Ticket", reporter: reporter, priority: "high")

      get maintenance_tickets_path, params: { sort: "priority", direction: "asc" }

      titles = Nokogiri::HTML(response.body).css("tbody tr").map { |row| row.at_css("td").text.strip }
      expect(titles).to eq([ "High Priority Ticket", "Medium Priority Ticket", "Low Priority Ticket" ])
    end
  end

  describe "GET /issues sorted by reporter for a technician" do
    before { sign_in technician }

    it "sorts self-reported and assigned tickets by the reporting user's name" do
      create_ticket(
        title: "Jamie's Report",
        reporter: reporter,
        assigned_technician: technician,
        status: "assigned"
      )
      create_ticket(title: "Alex's Report", reporter: technician)

      get maintenance_tickets_path, params: { sort: "reported_by", direction: "asc" }

      html = Nokogiri::HTML(response.body)
      titles = html.css("tbody tr").map { |row| row.at_css("td").text.strip }
      expect(titles).to eq([ "Alex's Report", "Jamie's Report" ])
      expect(html.at_css("th[aria-sort='ascending'] a").text).to include("Reported by")
    end
  end

  describe "GET /issues/:id" do
    before { sign_in reporter }

    it "allows a reporter to view their own ticket" do
      ticket = create_ticket(
        title: "My Detailed Ticket",
        reporter: reporter
      )

      get maintenance_ticket_path(ticket)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("My Detailed Ticket")
    end

    it "allows a reporter to view another person's ticket details" do
      ticket = create_ticket(
        title: "Shared Equipment Ticket",
        reporter: other_reporter
      )

      get maintenance_ticket_path(ticket)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Shared Equipment Ticket")
    end

    it "expands and shows all repair records from server-rendered links" do
      ticket = create_ticket(title: "Pump repair history", reporter: reporter)
      ticket.update!(status: "in_progress", assigned_technician: technician)
      6.times do |index|
        ticket.repair_records.create!(
          technician: technician,
          title: "Repair #{index + 1}",
          description: "Repair notes #{index + 1}."
        )
      end

      get maintenance_ticket_path(ticket), params: {
        repair_records_order: "desc",
        show_all_repair_records: "true",
        expand_repair_records: "true"
      }

      expect(response).to have_http_status(:ok)
      history = Nokogiri::HTML(response.body).at_css(".ticket-repair-history__table")
      expect(history.css("tbody tr").length).to eq(6)
      expect(history.css("tbody details[open]").length).to eq(6)
      expect(history.css("tbody tr summary").map(&:text))
        .to eq([ "Repair 6", "Repair 5", "Repair 4", "Repair 3", "Repair 2", "Repair 1" ])
    end
  end

  describe "unauthenticated access" do
    it "redirects users who are not signed in" do
      get maintenance_tickets_path

      expect(response).to redirect_to(new_user_session_path)
    end
  end
end
