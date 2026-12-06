require "rails_helper"

RSpec.describe EquipmentController, type: :controller do
  render_views

  let(:attributes) { { name: "Oscilloscope", asset_identifier: "LAB-001", location: "Lab A", status: "Available", model_number: "M-1", serial_number: "SN-1", equipment_year: 2020 } }
  let(:item) { Equipment.create!(attributes) }

  # Issue #4 will supply these Devise methods and the User#manager? role.
  # Until then, isolate the equipment controller against that explicit contract.
  before do
    controller.define_singleton_method(:authenticate_user!) { }
    controller.define_singleton_method(:current_user) { }
    controller.class.helper_method :current_user
    allow(controller).to receive(:current_user).and_return(
      double(manager?: true, name: "Test Manager", role: "manager")
    )
  end

  it "creates and reloads valid equipment" do
    expect { post :create, params: { equipment: attributes } }.to change(Equipment, :count).by(1)
    expect(Equipment.last.reload.name).to eq("Oscilloscope")
    expect(response).to redirect_to(equipment_path(Equipment.last))
  end

  it "shows field errors and preserves input after an invalid create" do
    expect { post :create, params: { equipment: attributes.merge(name: "") } }.not_to change(Equipment, :count)
    expect(response).to have_http_status(:unprocessable_content)
    expect(response.body).to include("name_errors", "LAB-001")
  end

  it "updates an existing record" do
    patch :update, params: { id: item.id, equipment: { location: "Lab B" } }
    expect(item.reload.location).to eq("Lab B")
  end

  it "does not persist invalid updates" do
    patch :update, params: { id: item.id, equipment: { name: "Changed", location: "" } }
    expect(response).to have_http_status(:unprocessable_content)
    expect(item.reload.name).to eq("Oscilloscope")
  end

  it "shows an empty state" do
    get :index
    expect(response.body).to include("No equipment has been registered.")
  end

  it "shows open tickets in a table and closed and rejected ticket histories" do
    company = Company.create!(name: "Equipment history company")
    reporter = User.create!(
      name: "Reporter",
      email: "equipment-history-reporter@example.com",
      password: "password123",
      role: "reporter",
      company: company
    )
    technician = User.create!(
      name: "Technician",
      email: "equipment-history-technician@example.com",
      password: "password123",
      role: "technician",
      company: company
    )

    ticket_groups = [
      [ "closed", Array.new(6, "closed") ],
      [ "open", %w[submitted assigned in_progress ready_for_verification submitted ready_for_verification] ],
      [ "rejected", [ "rejected" ] ]
    ]
    ticket_groups.each do |group, statuses|
      statuses.each_with_index do |status, index|
        closed_at_offset = { 4 => 5, 5 => 4 }.fetch(index, index)
        ticket = MaintenanceTicket.create!(
          title: "#{status.humanize} ticket #{index}",
          description: "Equipment history test.",
          priority: "medium",
          status: status,
          equipment: item,
          reporter: reporter,
          assigned_technician: %w[assigned in_progress].include?(status) ? technician : nil,
          created_at: Time.current + index.seconds,
          updated_at: Time.current + (group == "closed" ? closed_at_offset : index).seconds
        )
        if group == "open" && status == "in_progress"
          ticket.repair_records.create!(
            technician: technician,
            title: "Pump inspection",
            description: "Inspected the pump."
          )
        end
        next unless group == "closed" && [ 4, 5 ].include?(index)

        4.times do |repair_index|
          ticket.repair_records.create!(
            technician: technician,
            title: if index == 5
                     "Repair #{repair_index}"
                   else
                     "Repair #{repair_index} #{'x' * 35}"
                   end,
            description: "Repair detail."
          )
        end
      end
    end

    get :show, params: { id: item.id }

    expect(response).to have_http_status(:ok)
    html = Nokogiri::HTML(response.body)
    open_tickets = html.at_css("#open-maintenance-tickets")
    closed_tickets = html.at_css("#closed-maintenance-tickets")
    rejected_tickets = html.at_css("#rejected-maintenance-tickets")

    expect(html.css(".equipment-ticket-history h2").map(&:text))
      .to eq([
        "Open Maintenance Tickets",
        "Closed Maintenance Tickets",
        "Rejected Maintenance Tickets"
      ])
    expect(open_tickets.at_css("h2").text).to eq("Open Maintenance Tickets")
    expect(open_tickets["class"].split).to include("ticket-panel")
    expect(open_tickets.css("thead th").map { |header| header.text.gsub(header.at_css("a")&.text.to_s, "").squish })
      .to eq([ "Tickets", "Priority", "Repairs", "Date Reported", "Assigned Technician", "Status" ])
    expect(open_tickets.css("tbody tr").length).to eq(6)
    expect(open_tickets.text).to include("In progress", "Assigned")
    expect(open_tickets.text).to include(
      "Pump inspection", technician.name, "Date Reported", "Priority"
    )
    expect(open_tickets.text).not_to include("Rejected ticket 0", "Closed ticket")
    expect(closed_tickets.css("thead th").map { |header| header.text.gsub(header.at_css("a")&.text.to_s, "").squish })
      .to eq([ "Ticket", "Repairs", "Priority", "Date Closed", "Assigned Technician" ])
    expect(rejected_tickets.css("thead th").map { |header| header.text.gsub(header.at_css("a")&.text.to_s, "").squish })
      .to eq([ "Ticket", "Repairs", "Priority", "Date Closed", "Assigned Technician" ])
    expect(open_tickets.css("thead th")[2].at_css(".equipment-ticket-history__repair-toggle")).to be_present
    expect(closed_tickets.css("thead th")[0].at_css(".equipment-ticket-history__ticket-toggle")).to be_present
    expect(closed_tickets.css("thead th")[1].at_css(".equipment-ticket-history__repair-toggle")).to be_present
    expect(closed_tickets.css("tbody tr").length).to eq(5)
    expect(closed_tickets.css("tbody tr[hidden]")).to be_empty
    expect(closed_tickets.at_css("tbody tr:first-child td:first-child a").text)
      .to include("Closed ticket 4")
    expect(closed_tickets.at_css("tbody tr:nth-child(2) td:first-child a").text)
      .to include("Closed ticket 5")
    show_all_link = closed_tickets.parent.at_css(".equipment-ticket-history__ticket-toggle")
    expect(show_all_link.text).to eq("Show all tickets")
    expect(show_all_link["href"]).to eq(equipment_path(item, show_all_closed_tickets: "true"))
    expect(rejected_tickets.css("tbody tr").length).to eq(1)
    expect(rejected_tickets.text).to include("Rejected ticket 0")
    closed_ticket = MaintenanceTicket.find_by!(title: "Closed ticket 5")
    closed_row = closed_tickets.css("tbody tr").find do |row|
      row.at_css("td:first-child a")["href"] == maintenance_ticket_path(closed_ticket)
    end
    expect(closed_row.at_css("details summary").text).to eq("4 repairs")
    expect(closed_row.at_css("details[open]")).to be_nil
    expect(closed_row.css("td")[2].text.squish).to eq("Medium")
    expect(closed_row.css("td")[3].text.squish)
      .to eq(closed_ticket.updated_at.strftime("%m/%d/%y"))
    expect(closed_row.css("td")[4].text.squish).to eq("Unassigned")
    expected_repairs = closed_ticket.repair_records.order(created_at: :desc, id: :desc).map do |repair|
      "#{repair.title} - #{repair.created_at.strftime('%m/%d/%y')} - #{technician.name}"
    end
    expect(closed_row.css(".equipment-ticket-history__repairs li").map { |repair| repair.text.squish })
      .to eq(expected_repairs)
    long_title_ticket = closed_tickets.css("tbody tr").find do |row|
      row.text.include?("Closed ticket 4")
    end
    long_title_repairs = MaintenanceTicket.find_by!(title: "Closed ticket 4")
      .repair_records.order(created_at: :desc, id: :desc).to_a
    expect(long_title_ticket.css(".equipment-ticket-history__repairs li").length)
      .to eq(long_title_repairs.length)
    expect(long_title_ticket.text).to include(long_title_repairs.first.title, technician.name)
    no_repairs_ticket = closed_tickets.at_css("tbody tr:nth-child(3)")
    expect(no_repairs_ticket.at_css("details")).to be_nil
    expect(no_repairs_ticket.at_css(".equipment-ticket-history__empty-repairs").text)
      .to eq("No repairs")
    expect(closed_tickets.parent.at_css("[data-equipment-ticket-list-toggle]")).to be_nil

    get :show, params: { id: item.id, show_all_closed_tickets: "true" }
    all_closed_tickets = Nokogiri::HTML(response.body).at_css("#closed-maintenance-tickets")
    expect(all_closed_tickets.css("tbody tr").length).to eq(6)
    expect(all_closed_tickets.css("tbody tr td:first-child a").map do |link|
      link.text.split(" / ", 2).last
    end).to eq([
      "Closed ticket 4",
      "Closed ticket 5",
      "Closed ticket 3",
      "Closed ticket 2",
      "Closed ticket 1",
      "Closed ticket 0"
    ])
    expect(all_closed_tickets.parent.at_css(".equipment-ticket-history__ticket-toggle").text)
      .to eq("Show 5 most recent tickets")
  end

  it "renders creation and edit forms" do
    get :new
    expect(response.body).to include("Create equipment")
    get :edit, params: { id: item.id }
    expect(response.body).to include("Save changes")
  end

  it "does not delete on the confirmation GET" do
    id = item.id
    expect { get :confirm_destroy, params: { id: id } }.not_to change(Equipment, :count)
    expect(response.body).to include("Confirm removal", "Cancel")
  end

  it "removes confirmed equipment" do
    id = item.id
    expect { delete :destroy, params: { id: id } }.to change(Equipment, :count).by(-1)
    expect(response).to redirect_to(equipment_index_path)
  end

  it "reports a blocked deletion without claiming success" do
    allow(Equipment).to receive(:find).and_return(item)
    item.errors.add(:base, "Equipment with maintenance history cannot be removed.")
    allow(item).to receive(:destroy).and_return(false)
    delete :destroy, params: { id: item.id }
    expect(response).to redirect_to(equipment_path(item))
    expect(flash[:alert]).to include("maintenance history")
    expect(Equipment.exists?(item.id)).to be(true)
  end

  it "returns a controlled response for missing equipment" do
    get :show, params: { id: 0 }
    expect(response).to have_http_status(:not_found)
  end

  context "as a technician" do
    before do
      allow(controller).to receive(:current_user).and_return(
        double(manager?: false, name: "Test Technician", role: "technician")
      )
    end

    it "allows listing and viewing equipment without modification links" do
      item
      get :index
      expect(response).to have_http_status(:ok)
      expect(response.body).not_to include("Add equipment")
      get :show, params: { id: item.id }
      expect(response.body).to include("Oscilloscope", "Available")
      expect(response.body).not_to include("Edit equipment")
      expect(response.body).not_to include("Remove equipment")
    end

    context "as a reporter" do
      before do
        allow(controller).to receive(:current_user).and_return(
          double(manager?: false, name: "Test Reporter", role: "reporter")
        )
      end

      it "forbids direct equipment changes without changing data" do
        item
        before_data = Equipment.order(:id).map(&:attributes)

        post :create, params: { equipment: attributes.merge(name: "Unauthorized") }
        expect(response).to have_http_status(:forbidden)
        expect(Equipment.order(:id).map(&:attributes)).to eq(before_data)

        patch :update, params: { id: item.id, equipment: { name: "Unauthorized" } }
        expect(response).to have_http_status(:forbidden)
        expect(Equipment.order(:id).map(&:attributes)).to eq(before_data)

        delete :destroy, params: { id: item.id }
        expect(response).to have_http_status(:forbidden)
        expect(Equipment.order(:id).map(&:attributes)).to eq(before_data)
      end
    end

    [ :new, :edit, :confirm_destroy ].each do |action|
      it "forbids the #{action} page" do
        get action, params: { id: item.id }
        expect(response).to have_http_status(:forbidden)
      end
    end

    [ [ :post, :create ], [ :patch, :update ], [ :delete, :destroy ] ].each do |verb, action|
      it "forbids direct #{action} without changing data" do
        item
        before_data = Equipment.order(:id).map(&:attributes)
        public_send(verb, action, params: { id: item.id, equipment: attributes.merge(name: "Unauthorized") })
        expect(response).to have_http_status(:forbidden)
        expect(Equipment.order(:id).map(&:attributes)).to eq(before_data)
      end
    end
  end

  it "requires authentication before looking up equipment" do
    allow(controller).to receive(:authenticate_user!) { controller.head :unauthorized }
    get :show, params: { id: item.id }
    expect(response).to have_http_status(:unauthorized)
  end

    context "equipment record details" do
    let(:record_details) do
      {
        manufacture_date: "2020-05-15",
        specifications: "Supply voltage: 120 V"
      }
    end

    it "saves record details when a manager creates equipment" do
      post :create, params: {
        equipment: attributes.merge(record_details)
      }

      expect(response).to have_http_status(:redirect)

      saved = Equipment.find_by!(asset_identifier: "LAB-001")
      expect(saved.manufacture_date).to eq(Date.new(2020, 5, 15))
      expect(saved.specifications).to eq("Supply voltage: 120 V")
    end

    it "saves record details when a manager updates equipment" do
      patch :update, params: {
        id: item.id,
        equipment: record_details
      }

      expect(response).to have_http_status(:redirect)
      expect(item.reload.manufacture_date).to eq(Date.new(2020, 5, 15))
      expect(item.specifications).to eq("Supply voltage: 120 V")
    end

    it "allows technicians to read record details without edit controls" do
      item.update!(record_details)
      allow(controller).to receive(:current_user)
        .and_return(double(manager?: false, name: "Test Technician", role: "technician"))

      get :show, params: { id: item.id }

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("2020-05-15")
      expect(response.body).to include("Supply voltage: 120 V")
      expect(response.body).not_to include("Edit equipment")
      expect(response.body).not_to include("Remove equipment")
    end

    it "prevents technicians from changing record details" do
      item.update!(record_details)
      allow(controller).to receive(:current_user)
        .and_return(double(manager?: false, name: "Test Technician", role: "technician"))

      patch :update, params: {
        id: item.id,
        equipment: {
          manufacture_date: "2025-01-01",
          specifications: "Unauthorized change"
        }
      }

      expect(response).to have_http_status(:forbidden)
      expect(item.reload.manufacture_date).to eq(Date.new(2020, 5, 15))
      expect(item.specifications).to eq("Supply voltage: 120 V")
    end

    it "displays placeholders when optional record details are absent" do
      item.update_columns(model_number: nil, serial_number: nil, equipment_year: nil)
      get :show, params: { id: item.id }

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Manufacture date", "Specifications")
      expect(response.body.scan("Not provided.").length).to eq(6)
    end
  end
end
