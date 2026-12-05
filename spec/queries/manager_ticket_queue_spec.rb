require "spec_helper"
require "active_record"
require "sqlite3"
require_relative "../../app/queries/ticket_queue"

# A separate connection exercises real SQL without booting the incomplete Rails
# model foundation or touching the application's development/test databases.
module ManagerTicketQueueSpec
  class Record < ActiveRecord::Base
    self.abstract_class = true
  end

  class User < Record
    self.table_name = "queue_users"
  end

  class Equipment < Record
    self.table_name = "queue_equipment"
  end

  # These query fixtures isolate SQL behavior from production model validations.
  class Ticket < Record
    self.table_name = "tickets"

    belongs_to :equipment, class_name: "ManagerTicketQueueSpec::Equipment", optional: true
    belongs_to :reporter, class_name: "ManagerTicketQueueSpec::User", optional: true
    belongs_to :assigned_technician, class_name: "ManagerTicketQueueSpec::User", optional: true
  end
end

RSpec.describe TicketQueue do
  let(:model) { ManagerTicketQueueSpec::Ticket }
  let(:now) { Time.utc(2026, 10, 30, 12) }

  before(:context) do
    ManagerTicketQueueSpec::Record.establish_connection(adapter: "sqlite3", database: ":memory:")
    connection = ManagerTicketQueueSpec::Record.connection
    connection.create_table(:queue_users) { |t| t.string :name }
    connection.create_table(:queue_equipment) do |t|
      t.string :name
      t.string :asset_identifier
    end
    connection.create_table(:tickets) do |t|
      t.string :title
      t.string :status
      t.string :priority
      t.integer :reporter_id
      t.integer :equipment_id
      t.integer :assigned_technician_id
      t.datetime :created_at
    end
  end

  after(:context) { ManagerTicketQueueSpec::Record.remove_connection }
  before do
    model.delete_all
    ManagerTicketQueueSpec::User.delete_all
    ManagerTicketQueueSpec::Equipment.delete_all
  end

  def create_ticket(status: "submitted", priority: "medium", created_at: now, reporter_id: 1)
    model.create!(status: status, priority: priority, created_at: created_at, reporter_id: reporter_id)
  end

  def queue(**options)
    described_class.new(scope: model.all, **options)
  end

  it "searches partial titles and equipment fields without changing the caller's scope" do
    asset = ManagerTicketQueueSpec::Equipment.create!(name: "Forklift", asset_identifier: "FL-012")
    match = model.create!(title: "Hydraulic leak", equipment: asset, status: "submitted", priority: "high", reporter_id: 1)
    model.create!(title: "Hydraulic leak", equipment: asset, status: "submitted", priority: "high", reporter_id: 2)
    %w[HYDRAULIC forklift fl-01].each do |term|
      result = described_class.new(scope: model.where(reporter_id: 1), query: " #{term} ")
      expect(result.tickets).to eq([ match ])
    end
  end

  it "matches exact ticket IDs, optionally prefixed with a hash" do
    ticket = create_ticket
    expect(queue(query: ticket.id.to_s).tickets).to eq([ ticket ])
    expect(queue(query: "##{ticket.id}").tickets).to eq([ ticket ])
    expect(queue(query: "9" * 19).tickets).to be_empty
  end

  it "treats wildcard and quote characters literally and keeps title matches without equipment" do
    match = model.create!(title: "100%_! O'Brien", status: "submitted", priority: "high")
    model.create!(title: "100xx other", status: "submitted", priority: "high")
    [ "%", "_", "!", "O'Brien" ].each { |term| expect(queue(query: term).tickets).to eq([ match ]) }
    expect(queue(query: "' OR 1=1 --").tickets).to be_empty
  end

  it "normalizes blank and malformed search values and bounds search length" do
    ticket = create_ticket
    [ nil, "", "  ", [], {} ].each { |term| expect(queue(query: term).tickets).to eq([ ticket ]) }
    expect(queue(query: "a" * 250).query.length).to eq(200)
  end

  it "applies search and status before sorting and pagination" do
    matches = Array.new(26) { |index| model.create!(title: "Pump leak", status: "closed", priority: "medium", created_at: now + index) }
    26.times { model.create!(title: "Other issue", status: "closed", priority: "medium", created_at: now + 100) }
    model.create!(title: "Pump leak", status: "submitted", priority: "medium")
    result = queue(query: "pump", status: "closed", sort: "newest", page: "2")
    expect(result.tickets).to eq([ matches.first ])
    expect(result.next_page?).to be false
  end

  it "defaults to submitted work across reporters" do
    active = %w[submitted assigned in_progress].each_with_index.map do |status, index|
      create_ticket(status: status, reporter_id: index + 1)
    end
    create_ticket(status: "closed")
    create_ticket(status: "ready_for_verification")

    expect(queue.tickets).to eq(active)
    expect(queue.status).to eq("submitted")
    expect(queue.sort).to eq("priority")
    expect(queue.page).to eq(1)
  end

  it "filters closed tickets" do
    create_ticket
    closed = create_ticket(status: "closed")

    expect(queue(status: "closed").tickets).to eq([ closed ])
  end

  it "filters verification tickets within the caller's scope before sorting and paginating" do
    %w[submitted rejected assigned in_progress closed].each { |status| create_ticket(status: status) }
    create_ticket(status: "ready_for_verification", reporter_id: 2)
    verification = Array.new(26) do |index|
      create_ticket(status: "ready_for_verification", created_at: now + index)
    end
    scope = model.where(reporter_id: 1)
    first_page = described_class.new(scope: scope, status: "ready_for_verification", sort: "newest")
    second_page = described_class.new(scope: scope, status: "ready_for_verification", sort: "newest", page: "2")

    expect(first_page.status).to eq("ready_for_verification")
    expect(first_page.tickets).to eq(verification.reverse.first(25))
    expect(first_page.next_page?).to be true
    expect(second_page.tickets).to eq([ verification.first ])
    expect(second_page.next_page?).to be false
  end

  it "includes every status for the all filter" do
    tickets = %w[submitted rejected assigned in_progress ready_for_verification closed]
      .map { |status| create_ticket(status: status) }

    expect(queue(status: "all").tickets).to eq(tickets)
  end

  it "preserves the caller's visibility boundary" do
    visible = create_ticket(reporter_id: 1)
    create_ticket(reporter_id: 2)
    result = described_class.new(scope: model.where(reporter_id: 1), status: "all")

    expect(result.tickets).to eq([ visible ])
  end

  it "orders by priority, then oldest date, then ID" do
    low = create_ticket(priority: "low", created_at: now - 100)
    medium = create_ticket(priority: "medium", created_at: now - 50)
    high_new = create_ticket(priority: "high", created_at: now + 1)
    high_old = create_ticket(priority: "high")
    high_tie = create_ticket(priority: "high")

    expect(queue.tickets).to eq([ high_old, high_tie, high_new, medium, low ])
  end

  it "orders newest first with a descending ID tie breaker" do
    old = create_ticket(priority: "high", created_at: now - 1)
    first = create_ticket(priority: "low")
    second = create_ticket(priority: "low")

    expect(queue(sort: "newest").tickets).to eq([ second, first, old ])
  end

  it "orders oldest first with an ascending ID tie breaker" do
    new = create_ticket(priority: "high", created_at: now + 1)
    first = create_ticket(priority: "low")
    second = create_ticket(priority: "low")

    expect(queue(sort: "oldest").tickets).to eq([ first, second, new ])
  end

  it "replaces existing ordering without removing existing restrictions" do
    first = create_ticket
    second = create_ticket
    result = described_class.new(scope: model.order(id: :desc), sort: "oldest")

    expect(result.tickets).to eq([ first, second ])
  end

  it "defaults malformed filter and sort values without executing them as SQL" do
    active = create_ticket
    create_ticket(status: "closed")

    [ nil, "", "unsupported", "closed OR 1=1", [], {} ].each do |value|
      result = queue(status: value, sort: value)
      expect(result.status).to eq("submitted")
      expect(result.sort).to eq("priority")
      expect(result.tickets).to eq([ active ])
    end
  end

  it "defaults malformed or excessive page values to page one" do
    [ nil, "", "abc", "1.5", "2junk", "-1", "0", 0, [], {}, "9" * 100, described_class::MAX_PAGE + 1 ].each do |value|
      expect(queue(page: value).page).to eq(1)
    end
  end

  it "accepts positive integer pages from query strings or Ruby callers" do
    expect(queue(page: "2").page).to eq(2)
    expect(queue(page: 3).page).to eq(3)
  end

  it "accepts page 10,000 and resets larger pages to page one" do
    expect(queue(page: "10000").page).to eq(10_000)
    expect(queue(page: "10001").page).to eq(1)
  end

  it "returns an empty first page without navigation for an empty queue" do
    result = queue

    expect(result.tickets).to be_empty
    expect(result.next_page?).to be false
    expect(result.previous_page?).to be false
  end

  it "returns exactly 25 tickets without a next page when there are 25 matches" do
    25.times { create_ticket }
    result = queue

    expect(result.tickets.length).to eq(25)
    expect(result.next_page?).to be false
  end

  it "splits 26 matches across two pages without duplicates" do
    tickets = Array.new(26) { create_ticket }
    first_page = queue
    second_page = queue(page: "2")

    expect(first_page.tickets).to eq(tickets.first(25))
    expect(first_page.next_page?).to be true
    expect(first_page.previous_page?).to be false
    expect(second_page.tickets).to eq(tickets.last(1))
    expect(second_page.next_page?).to be false
    expect(second_page.previous_page?).to be true
  end

  it "does not offer a next page beyond the practical page cap" do
    stub_const("TicketQueue::MAX_PAGE", 1)
    26.times { create_ticket }

    expect(queue.next_page?).to be false
  end

  it "filters and orders before paginating" do
    26.times { create_ticket(status: "closed") }
    active = Array.new(26) { |index| create_ticket(created_at: now + index) }
    result = queue(sort: "newest", page: "2")

    expect(result.tickets).to eq([ active.first ])
    expect(result.status).to eq("submitted")
    expect(result.sort).to eq("newest")
  end

  it "returns no tickets for an out-of-range page" do
    create_ticket
    result = queue(page: "100")

    expect(result.tickets).to be_empty
    expect(result.next_page?).to be false
    expect(result.previous_page?).to be true
  end

  it "fetches at most 26 rows and reuses them for pagination metadata" do
    30.times { create_ticket }
    statements = []
    subscriber = lambda do |*args|
      payload = args.last
      statements << payload[:sql] if payload[:sql].match?(/SELECT.*FROM "tickets"/)
    end
    result = queue

    ActiveSupport::Notifications.subscribed(subscriber, "sql.active_record") do
      expect(result.tickets.length).to eq(25)
      expect(result.next_page?).to be true
      result.tickets
    end

    expect(statements.length).to eq(1)
    expect(statements.first).to include("LIMIT ?")
  end

  def association_read_count(scope)
    statements = []
    subscriber = lambda do |*args|
      payload = args.last
      statements << payload[:sql] if payload[:name] != "SCHEMA" && payload[:sql].start_with?("SELECT")
    end

    ActiveSupport::Notifications.subscribed(subscriber, "sql.active_record") do
      result = described_class.new(scope: scope.preload(:equipment, :reporter, :assigned_technician))
      result.tickets.each do |ticket|
        ticket.equipment.name
        ticket.reporter.name
        ticket.assigned_technician&.name
      end
    end
    statements.length
  end

  it "loads associations in a fixed number of queries for one or 25 tickets" do
    reporter = ManagerTicketQueueSpec::User.create!(name: "Reporter")
    technician = ManagerTicketQueueSpec::User.create!(name: "Technician")
    equipment = ManagerTicketQueueSpec::Equipment.create!(name: "Pump")
    tickets = Array.new(25) do
      model.create!(status: "assigned", priority: "high", created_at: now,
        reporter: reporter, equipment: equipment, assigned_technician: technician)
    end

    single_row_reads = association_read_count(model.where(id: tickets.first.id))
    full_page_reads = association_read_count(model.all)

    expect(single_row_reads).to eq(4)
    expect(full_page_reads).to eq(single_row_reads)
  end

  it "keeps unassigned tickets in the results when preloading associations" do
    reporter = ManagerTicketQueueSpec::User.create!(name: "Reporter")
    equipment = ManagerTicketQueueSpec::Equipment.create!(name: "Pump")
    unassigned = model.create!(status: "submitted", priority: "high", created_at: now,
      reporter: reporter, equipment: equipment)
    result = described_class.new(scope: model.preload(:equipment, :reporter, :assigned_technician))

    expect(result.tickets).to eq([ unassigned ])
    expect(result.tickets.first.assigned_technician).to be_nil
    expect(result.tickets.first.equipment.name).to eq("Pump")
    expect(result.tickets.first.reporter.name).to eq("Reporter")
  end
end
