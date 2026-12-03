require "rails_helper"

RSpec.describe "maintenance_tickets/show", type: :view do
  let(:company) { Company.create!(name: "Ticket details test company") }
  let(:equipment) do
    Equipment.create!(
      name: "Water Pump",
      asset_identifier: "PUMP-001",
      location: "Building A",
      status: "Available"
    )
  end
  let(:reporter) do
    User.create!(
      name: "Jamie Reporter",
      email: "jamie@example.com",
      password: "password",
      role: "reporter",
      company: company
    )
  end
  let(:ticket) do
    MaintenanceTicket.create!(
      title: "Pump overheats",
      description: "The pump stops during operation.",
      priority: "high",
      status: "in_progress",
      equipment: equipment,
      reporter: reporter
    )
  end
  let(:unrepaired_ticket) do
    MaintenanceTicket.create!(
      title: "Pump needs inspection",
      description: "The pump needs inspection.",
      priority: "medium",
      status: "submitted",
      equipment: equipment,
      reporter: reporter
    )
  end

  before do
    view.define_singleton_method(:current_user) { nil }
  end

  describe "shared information" do
    it "renders ticket details and links to the associated equipment" do
      assigned_technician = User.create!(
        name: "Taylor Technician",
        email: "shared-ticket-technician@example.com",
        password: "password",
        role: "technician",
        company: company
      )
      ticket.update!(assigned_technician: assigned_technician)

      render partial: "maintenance_tickets/shared_information", locals: { ticket: ticket }
      html = Nokogiri::HTML.fragment(rendered)

      expect(html.at_css("h1").text).to eq("##{ticket.id} / Pump overheats")
      expect(html.at_css(".ticket-details").text).to include(
        "Issue Description", "The pump stops during operation.",
        "Reported By:", "Jamie Reporter", "Assigned Technician:", "Taylor Technician",
        "Created:"
      )
      expect(html.at_css(".ticket-details").text).not_to include("Status")
      expect(html.at_css(".ticket-details").text).not_to include("Last updated")
      expect(html.at_css(".ticket-details__header > .ticket-details__priority")["aria-label"])
        .to eq("Priority: High")
      expect(html.at_css(".ticket-details__priority").text.strip).to eq("High")
      created_at = html.at_css(".ticket-details__metadata-row time")
      expect(created_at["datetime"]).to eq(ticket.created_at.iso8601)
      expect(created_at["data-local-time"]).to be_nil
      expect(created_at.text.strip)
        .to eq(ticket.created_at.in_time_zone("Central Time (US & Canada)").to_fs(:long))
      expect(html.css(".ticket-details__metadata-row").map do |row|
        row.css("dt").map(&:text)
      end).to eq(
        [ [ "Reported By:", "Assigned Technician:", "Created:" ] ]
      )
    end

    it "shows unassigned when no technician is assigned" do
      render partial: "maintenance_tickets/shared_information", locals: { ticket: ticket }

      expect(Nokogiri::HTML.fragment(rendered).at_css(".ticket-details").text)
        .to include("Assigned Technician:", "Unassigned")
    end

    it "renders equipment details in a separate three-column panel without a title" do
      render partial: "maintenance_tickets/equipment_information", locals: { ticket: ticket }
      html = Nokogiri::HTML.fragment(rendered)
      panel = html.at_css(".ticket-equipment-panel")

      expect(panel.css("h1, h2, h3")).to be_empty
      expect(panel.css("dt").map(&:text)).to eq(
        [ "Equipment", "Equipment Identifier", "Location" ]
      )
      expect(panel.css("dd").map(&:text)).to eq(
        [ "Water Pump", "PUMP-001", "Building A" ]
      )
      expect(panel.at_css("a[href='#{equipment_path(equipment)}']").text).to eq("PUMP-001")
    end

    it "escapes ticket title and description instead of rendering markup" do
      ticket.update!(
        title: "<script>alert('title')</script>",
        description: "<img src=x onerror=alert('description')>"
      )

      render partial: "maintenance_tickets/shared_information", locals: { ticket: ticket }
      html = Nokogiri::HTML.fragment(rendered)

      expect(html.css("script, img")).to be_empty
      expect(html.text).to include("<script>alert('title')</script>")
      expect(html.text).to include("<img src=x onerror=alert('description')>")
    end
  end

  describe "repair records" do
    let(:technician) do
      User.create!(
        name: "Taylor Technician",
        email: "taylor@example.com",
        password: "password",
        role: "technician",
        company: company
      )
    end

    let(:other_technician) do
      User.create!(
        name: "Jordan Technician",
        email: "jordan@example.com",
        password: "password",
        role: "technician",
        company: company
      )
    end

    let!(:oldest_repair_record) do
      ticket.repair_records.create!(
        technician: technician,
        title: "Initial repair",
        description: "Replaced the motor.",
        created_at: Time.zone.parse("2026-11-15 09:00")
      )
    end
    let!(:newest_repair_record) do
      ticket.repair_records.create!(
        technician: other_technician,
        title: "Follow-up repair",
        description: "Adjusted the motor.",
        created_at: Time.zone.parse("2026-11-16 09:00")
      )
    end

    it "shows oldest records first with expandable titles and recorded times" do
      render partial: "maintenance_tickets/repair_records",
             locals: { ticket: ticket, order: "asc" }
      html = Nokogiri::HTML.fragment(rendered)
      table = html.at_css("table.ticket-repair-history__table")
      rows = table.css("tbody tr")

      expect(html.at_css(".ticket-repair-history h2")).to be_nil
      expect(html.at_css(".ticket-repair-history")["aria-label"]).to eq("Repair history")
      expect(html.css("ul, ol")).to be_empty
      expect(table.css("th").map { |header| header.text.gsub(/\s+/, " ").strip }).to eq(
        [ "Repair Expand all", "Recorded at ↑", "Technician" ]
      )
      expect(table.at_css(".ticket-repair-history__toggle")["href"])
        .to include("expand_repair_records=true")
      expect(table.css("details[open]")).to be_empty
      expect(table.at_css("th[aria-sort='ascending']")).to be_present
      expect(rows.map { |row| row.at_css("details summary").text }).to eq(
        [ "Initial repair", "Follow-up repair" ]
      )
      expect(rows.first.at_css("details p").text).to eq("Replaced the motor.")
      expect(rows.first.at_css("time")["datetime"]).to eq(oldest_repair_record.created_at.iso8601)
      expect(rows.first.at_css("time")["data-local-time"]).to be_nil
      expect(rows.first.text).to include(
        oldest_repair_record.created_at.strftime("%m/%d/%y %I:%M %p")
      )
      expect(rows.map { |row| row.css("td")[2].text.strip })
        .to eq([ technician.name, other_technician.name ])
      expect(table.at_css("th[aria-sort] a")["href"]).to include("repair_records_order=desc")
    end

    it "sorts newest first when the recorded-at header is selected" do
      render partial: "maintenance_tickets/repair_records",
             locals: { ticket: ticket, order: "desc" }
      html = Nokogiri::HTML.fragment(rendered)
      table = html.at_css("table.ticket-repair-history__table")

      expect(table.at_css("th[aria-sort='descending']")).to be_present
      expect(table.css("tbody tr details summary").map(&:text)).to eq(
        [ "Follow-up repair", "Initial repair" ]
      )
      expect(table.at_css("th[aria-sort] a")["href"]).to include("repair_records_order=asc")
    end

    it "shows the five latest records and links to show all records" do
      4.times do |index|
        ticket.repair_records.create!(
          technician: technician,
          title: "Earlier repair #{index + 1}",
          description: "Older repair notes.",
          created_at: Time.zone.parse("2026-11-#{11 + index} 09:00")
        )
      end

      render partial: "maintenance_tickets/repair_records",
             locals: { ticket: ticket, order: "asc" }
      html = Nokogiri::HTML.fragment(rendered)
      table = html.at_css("table.ticket-repair-history__table")

      expect(table.css("tbody tr").map { |row| row.at_css("summary").text }).to eq(
        [ "Earlier repair 2", "Earlier repair 3", "Earlier repair 4", "Initial repair", "Follow-up repair" ]
      )
      expect(table.css("tbody tr[hidden]")).to be_empty
      show_all_link = html.at_css(".ticket-repair-history__show-all")
      expect(show_all_link.text.strip)
        .to eq("Show all repair records")
      expect(show_all_link["aria-controls"])
        .to eq("ticket-repair-records")
      expect(show_all_link["aria-expanded"])
        .to eq("false")
      expect(show_all_link["href"]).to include("show_all_repair_records=true")

      render partial: "maintenance_tickets/repair_records",
             locals: { ticket: ticket, order: "asc", show_all_repair_records: true }
      expanded_html = Nokogiri::HTML.fragment(rendered)
      expanded_table = expanded_html.at_css("table.ticket-repair-history__table")
      expect(expanded_table.css("tbody tr").map { |row| row.at_css("summary").text }).to eq(
        [ "Earlier repair 1", "Earlier repair 2", "Earlier repair 3",
          "Earlier repair 4", "Initial repair", "Follow-up repair" ]
      )
      expect(expanded_html.at_css(".ticket-repair-history__show-all").text.strip)
        .to eq("Show 5 latest repair records")
    end

    it "expands and collapses all visible repair descriptions through server-rendered links" do
      render partial: "maintenance_tickets/repair_records",
             locals: { ticket: ticket, order: "asc", expand_repair_records: true }
      html = Nokogiri::HTML.fragment(rendered)
      table = html.at_css("table.ticket-repair-history__table")

      expect(table.css("tbody details[open]").size).to eq(2)
      collapse_link = html.at_css(".ticket-repair-history__toggle")
      expect(collapse_link.text.strip).to eq("Collapse all")
      expect(collapse_link["href"]).not_to include("expand_repair_records=true")
    end

    it "shows edit and delete controls only to the assigned technician" do
      ticket.update!(assigned_technician: technician)
      signed_in_user = technician
      view.define_singleton_method(:current_user) { signed_in_user }

      render partial: "maintenance_tickets/repair_records",
             locals: { ticket: ticket, order: "asc" }
      html = Nokogiri::HTML.fragment(rendered)

      edit_links = html.css("a.ticket-repair-history__edit")
      expect(edit_links.map(&:text)).to eq(%w[Edit Edit])
      expect(edit_links.map { |link| link["href"] }).to eq([
        maintenance_ticket_path(
          ticket,
          edit_repair_record_id: oldest_repair_record.id,
          repair_records_order: "asc"
        ),
        maintenance_ticket_path(
          ticket,
          edit_repair_record_id: newest_repair_record.id,
          repair_records_order: "asc"
        )
      ])
      expect(html.css(".ticket-repair-history__delete-confirmation summary").map { |summary| summary.text.strip })
        .to eq(%w[Delete Delete])
      expect(html.css(".ticket-repair-history__delete-confirmation form").size).to eq(2)
      expect(html.css(".ticket-repair-history__delete-confirmation form[data-remote]")).to be_empty
      expect(html.css(".ticket-repair-history__delete-confirmation input[name='_method'][value='delete']").size).to eq(2)
      expect(html.css(".ticket-repair-history__delete-confirmation button").map(&:text))
        .to eq(%w[Confirm Confirm])
      expect(html.css(".ticket-repair-history__delete-confirmation").map(&:text).join)
        .to include("Delete this repair record?", "Confirm", "Cancel")
      expect(html.css(".ticket-repair-history__delete-confirmation a[href='#']")).to be_empty
    end

    it "hides edit and delete controls after the ticket leaves editable statuses" do
      ticket.update!(
        assigned_technician: technician,
        status: "ready_for_verification"
      )
      signed_in_user = technician
      view.define_singleton_method(:current_user) { signed_in_user }

      render partial: "maintenance_tickets/repair_records",
             locals: { ticket: ticket, order: "asc" }
      html = Nokogiri::HTML.fragment(rendered)

      expect(html.css(".ticket-repair-history__edit, .ticket-repair-history__delete"))
        .to be_empty
    end

    it "does not render repair editing controls for a closed ticket" do
      ticket.update!(assigned_technician: technician, status: "closed")
      signed_in_user = technician
      view.define_singleton_method(:current_user) { signed_in_user }
      assign(:maintenance_ticket, ticket)
      assign(:ticket_action_partials, [])
      assign(:new_repair_record, ticket.repair_records.build)

      render template: "maintenance_tickets/show"
      html = Nokogiri::HTML.fragment(rendered)

      expect(html.css(".ticket-repair-panel form")).to be_empty
      expect(html.css(".ticket-repair-history__edit, .ticket-repair-history__delete"))
        .to be_empty
      expect(html.at_css(".ticket-status-update__current-status").text.strip).to eq("Closed")
    end

    it "renders the add form without hidden edit panels" do
      ticket.update!(assigned_technician: technician)
      signed_in_user = technician
      view.define_singleton_method(:current_user) { signed_in_user }
      assign(:maintenance_ticket, ticket)
      assign(:ticket_action_partials, [ "repair_record_form" ])
      assign(:new_repair_record, ticket.repair_records.build)

      render template: "maintenance_tickets/show"
      html = Nokogiri::HTML.fragment(rendered)

      expect(html.css("[data-repair-panel]")).to be_empty
      expect(html.css(".ticket-repair-panel form[method='post']").size).to eq(1)
      expect(
        html.at_css('.ticket-repair-panel input[name="repair_record[title]"]')["required"]
      ).to eq("required")
      expect(
        html.at_css('.ticket-repair-panel textarea[name="repair_record[description]"]')["required"]
      ).to be_nil
      expect(html.css(".ticket-show-content > .ticket-details.ticket-panel").size).to eq(1)
      expect(html.css(".ticket-show-content > .ticket-repair-history.ticket-panel").size).to eq(1)
      expect(html.css(".ticket-side-panels > .ticket-panel").map do |panel|
        panel["class"].split.last
      end).to eq(%w[ticket-status-update ticket-repair-panel])
    end

    it "shows the selected repair editor in the add-repair panel with a cancel link" do
      ticket.update!(assigned_technician: technician)
      signed_in_user = technician
      view.define_singleton_method(:current_user) { signed_in_user }
      assign(:maintenance_ticket, ticket)
      assign(:ticket_action_partials, [ "repair_record_form" ])
      assign(:repair_record, oldest_repair_record)
      assign(:repair_records_order, "desc")
      assign(:show_all_repair_records, true)
      assign(:expand_repair_records, true)

      render template: "maintenance_tickets/show"
      html = Nokogiri::HTML.fragment(rendered)
      panel = html.at_css(".ticket-repair-panel")

      expect(panel.at_css("h2").text).to eq("Edit a Repair")
      expect(panel.at_css("form[action='#{maintenance_ticket_repair_record_path(ticket, oldest_repair_record)}']"))
        .to be_present
      expect(panel.at_css("form[method='post']")["action"])
        .to eq(maintenance_ticket_repair_record_path(ticket, oldest_repair_record))
      actions = panel.at_css(".ticket-repair-form__actions")
      save_button = actions.at_css("button[type='submit']")
      expect(save_button.text).to eq("Save changes")
      expect(save_button["form"]).to eq(panel.at_css("form")["id"])
      cancel_form = actions.at_css("form")
      expect(cancel_form["method"]).to eq("get")
      expect(cancel_form["action"]).to eq(maintenance_ticket_path(
        ticket,
        repair_records_order: "desc",
        show_all_repair_records: "true",
        expand_repair_records: "true"
      ))
      expect(cancel_form.at_css("button").text).to eq("Cancel")
    end

    it "marks repair validation errors to dismiss after five seconds" do
      repair_record = ticket.repair_records.build(technician: technician, title: "")
      repair_record.valid?

      render partial: "maintenance_tickets/repair_record_form",
             locals: { ticket: ticket, repair_record: repair_record }
      alert = Nokogiri::HTML.fragment(rendered).at_css("[role='alert']")

      expect(alert["data-repair-validation-errors"]).to eq("true")
      expect(alert["data-auto-dismiss"]).to eq("5000")
      expect(alert["class"]).to include("ticket-message--error")
      expect(alert.text.strip).to eq("Repair title can't be blank")
      expect(alert.css("ul, ol, li")).to be_empty
    end

    it "shows a labeled status selector and an inline five-second transition message" do
      ticket.update!(assigned_technician: technician)
      signed_in_user = technician
      view.define_singleton_method(:current_user) { signed_in_user }
      view.define_singleton_method(:flash) do
        { status_update: "Moved status from Assigned to In progress" }
      end

      render partial: "maintenance_tickets/status_update", locals: { ticket: ticket }
      html = Nokogiri::HTML.fragment(rendered)
      panel = html.at_css(".ticket-status-update")

      expect(panel.at_css("h2").text).to eq("Status")
      expect(panel.at_css("label[for='status']")).to be_nil
      expect(panel.at_css("select[aria-label='Choose a status']")).to be_present
      expect(panel.at_css("[role='status'][data-auto-dismiss='5000']").text.strip)
        .to eq("Moved status from Assigned to In progress")
    end

    it "shows the closure confirmation only while confirming a closed status" do
      signed_in_user = reporter
      view.define_singleton_method(:current_user) { signed_in_user }

      render partial: "maintenance_tickets/status_update", locals: { ticket: unrepaired_ticket }
      panel = Nokogiri::HTML.fragment(rendered).at_css(".ticket-status-update")
      options = panel.css("select option").map { |option| option["value"] }
      confirmation = panel.at_css(".ticket-status-update__closure-confirmation")
      checkbox = confirmation&.at_css("input[name='confirm_closure']")

      expect(options).to include("closed")
      expect(confirmation).to be_present
      expect(confirmation["hidden"]).to eq("")
      expect(confirmation.text).to include("Closing this ticket cannot be undone.")
      expect(checkbox).to be_present
      expect(checkbox["required"]).to be_nil

      render partial: "maintenance_tickets/status_update",
             locals: { ticket: unrepaired_ticket, confirm_closure: true }
      panel = Nokogiri::HTML.fragment(rendered).at_css(".ticket-status-update")
      confirmation = panel.at_css(".ticket-status-update__closure-confirmation")

      expect(panel.at_css("select option[selected]")["value"]).to eq("closed")
      expect(confirmation["hidden"]).to be_nil
    end

    it "does not show closure confirmation when verification is required" do
      signed_in_user = reporter
      view.define_singleton_method(:current_user) { signed_in_user }

      render partial: "maintenance_tickets/status_update", locals: { ticket: ticket }
      panel = Nokogiri::HTML.fragment(rendered).at_css(".ticket-status-update")

      expect(panel.at_css("select")).to be_nil
      expect(panel.at_css(".ticket-status-update__closure-confirmation")).to be_nil
    end

    it "keeps Submitted available to a reporter when it is the current status" do
      ticket.update!(status: "submitted")
      signed_in_user = reporter
      view.define_singleton_method(:current_user) { signed_in_user }

      render partial: "maintenance_tickets/status_update", locals: { ticket: ticket }
      panel = Nokogiri::HTML.fragment(rendered).at_css(".ticket-status-update")

      expect(panel.css("select option").map { |option| option["value"] })
        .to include("submitted")
    end

    it "shows the current status to a reporter who did not report the ticket" do
      ticket.update!(
        reporter: User.create!(
          name: "Another Reporter",
          email: "another-reporter@example.com",
          password: "password",
          role: "reporter",
          company: company
        )
      )
      signed_in_user = reporter
      view.define_singleton_method(:current_user) { signed_in_user }

      render partial: "maintenance_tickets/status_update", locals: { ticket: ticket }
      panel = Nokogiri::HTML.fragment(rendered).at_css(".ticket-status-update")

      expect(panel.at_css("select")).to be_nil
      expect(panel.text).not_to include("You can only update the status of tickets you reported.")
      expect(panel.at_css(".ticket-status-update__current-status").text.strip)
        .to eq("In progress")
    end

    it "shows only the current status when the signed-in user cannot change it" do
      signed_in_user = User.create!(
        name: "Assigned Technician",
        email: "assigned-technician@example.com",
        password: "password",
        role: "technician",
        company: company
      )
      view.define_singleton_method(:current_user) { signed_in_user }

      render partial: "maintenance_tickets/status_update", locals: { ticket: ticket }
      panel = Nokogiri::HTML.fragment(rendered).at_css(".ticket-status-update")

      expect(panel.at_css("select")).to be_nil
      expect(panel.at_css(".ticket-status-update__current-status").text.strip)
        .to eq("In progress")
      last_updated = panel.at_css(".ticket-status-update__last-updated time")
      expect(last_updated["datetime"]).to eq(ticket.updated_at.iso8601)
      expect(last_updated.text.strip).to eq(ticket.updated_at.strftime("%m/%d/%y %I:%M %p"))
      expect(panel.text).not_to include("Status changes aren't available")
    end

    it "shows a permission error after a reporter attempts to update someone else's ticket" do
      ticket.update!(
        reporter: User.create!(
          name: "Another Reporter",
          email: "another-reporter@example.com",
          password: "password",
          role: "reporter",
          company: company
        )
      )
      signed_in_user = reporter
      view.define_singleton_method(:current_user) { signed_in_user }
      view.define_singleton_method(:flash) do
        { alert: "You can only update the status of tickets you reported." }
      end

      render partial: "maintenance_tickets/status_update", locals: { ticket: ticket }
      error = Nokogiri::HTML.fragment(rendered)
        .at_css(".ticket-status-update [role='alert']")

      expect(error.text.strip)
        .to eq("You can only update the status of tickets you reported.")
      expect(Nokogiri::HTML.fragment(rendered)
        .at_css(".ticket-status-update__current-status").text.strip).to eq("In progress")
    end

    it "keeps status options for reporters who reported the ticket" do
      signed_in_user = reporter
      view.define_singleton_method(:current_user) { signed_in_user }

      render partial: "maintenance_tickets/status_update", locals: { ticket: unrepaired_ticket }
      panel = Nokogiri::HTML.fragment(rendered).at_css(".ticket-status-update")

      expect(panel.at_css("select[aria-label='Choose a status']")).to be_present
      expect(panel.at_css(".ticket-status-update__current-status")).to be_nil
    end

    it "shows repair update confirmation inside the repair panel" do
      ticket.update!(assigned_technician: technician)
      signed_in_user = technician
      view.define_singleton_method(:current_user) { signed_in_user }
      view.define_singleton_method(:flash) do
        { repair_record_update: "Repair record updated." }
      end
      assign(:maintenance_ticket, ticket)
      assign(:ticket_action_partials, [ "repair_record_form" ])
      assign(:new_repair_record, ticket.repair_records.build)

      render template: "maintenance_tickets/show"
      message = Nokogiri::HTML.fragment(rendered)
        .at_css(".ticket-repair-panel .ticket-message--success")

      expect(message.text.strip).to eq("Repair record updated.")
      expect(message["data-auto-dismiss"]).to eq("5000")
    end
  end

  it "shows status confirmations in the status panel" do
    view.define_singleton_method(:flash) do
      { status_update: "Moved status from Assigned to In progress" }
    end

    render partial: "maintenance_tickets/status_update", locals: { ticket: ticket }
    message = Nokogiri::HTML.fragment(rendered)
      .at_css(".ticket-status-update .ticket-message--success")

    expect(message.text.strip).to eq("Moved status from Assigned to In progress")
    expect(message["data-auto-dismiss"]).to eq("5000")
  end

  it "renders alert and priority feedback as separate messages on the detail page" do
    view.define_singleton_method(:flash) do
      { alert: "You are not allowed to set this status.", priority_update: "Ticket priority updated successfully." }
    end
    assign(:maintenance_ticket, ticket)
    assign(:ticket_action_partials, [])

    render template: "maintenance_tickets/show"
    html = Nokogiri::HTML.fragment(rendered)

    expect(html.at_css(".ticket-page-feedback > [role='alert']").text.strip)
      .to eq("You are not allowed to set this status.")
    expect(html.at_css(".ticket-page-feedback > [role='status']").text.strip)
      .to eq("Ticket priority updated successfully.")
  end

  it "renders shared details and the controller-selected action partials on the show page" do
    assign(:maintenance_ticket, ticket)
    assign(:ticket_action_partials, %w[technician_assignment priority_update])
    allow(view).to receive(:render).and_call_original

    render template: "maintenance_tickets/show"
    html = Nokogiri::HTML.fragment(rendered)

    expect(view).to have_received(:render).with(
      "maintenance_tickets/priority_update",
      ticket: ticket
    )
    expect(view).to have_received(:render).with(
      "maintenance_tickets/technician_assignment",
      ticket: ticket
    )
    expect(html.at_css("#ticket-details-title").text).to eq("##{ticket.id} / Pump overheats")
    expect(html.at_css(".ticket-equipment-panel").previous_element)
      .to eq(html.at_css(".ticket-details"))
    expect(html.at_css("a[href='#{new_maintenance_ticket_path}']").text).to eq("Report Another Problem")
    expect(html.text).to include("The pump stops during operation.", "Jamie Reporter")
  end
end
