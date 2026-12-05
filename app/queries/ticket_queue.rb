# Filters, orders, and paginates an already-authorized ticket scope.
# The caller must restrict visibility before passing the scope, such as
# limiting a technician's queue to tickets assigned to them.
# This class does not perform authentication or authorization.
class TicketQueue
  PAGE_SIZE = 25
  STATUS_OPTIONS = %w[submitted ready_for_verification closed all].freeze
  SORT_OPTIONS = %w[priority newest oldest].freeze
  SUBMITTED_STATUSES = %w[submitted assigned in_progress].freeze
  # Bound pagination to a practical number of pages.
  MAX_PAGE = 10_000

  attr_reader :status, :sort, :page, :query

  def initialize(scope:, status: nil, sort: nil, page: nil, query: nil)
    @scope = scope
    @status = STATUS_OPTIONS.include?(status) ? status : "submitted"
    @sort = SORT_OPTIONS.include?(sort) ? sort : "priority"
    @page = normalize_page(page)
    @query = query.is_a?(String) ? query.strip[0, 200] : ""
  end

  def tickets
    page_rows.first(PAGE_SIZE)
  end

  def next_page?
    page < MAX_PAGE && page_rows.length > PAGE_SIZE
  end

  def previous_page?
    page > 1
  end

  private

  def normalize_page(value)
    return 1 unless value.is_a?(String) || value.is_a?(Integer)
    return 1 unless value.to_s.match?(/\A[0-9]{1,19}\z/)

    number = value.to_i
    number.between?(1, MAX_PAGE) ? number : 1
  end

  def filtered_scope
    case status
    when "submitted" then @scope.where(status: SUBMITTED_STATUSES)
    when "ready_for_verification" then @scope.where(status: "ready_for_verification")
    when "closed" then @scope.where(status: "closed")
    else @scope
    end
  end

  def ordering
    table = @scope.klass.arel_table
    case sort
    when "newest"
      [ table[:created_at].desc, table[:id].desc ]
    when "oldest"
      [ table[:created_at].asc, table[:id].asc ]
    else
      priority = Arel::Nodes::Case.new(table[:priority])
        .when("high").then(0).when("medium").then(1).when("low").then(2).else(3)
      [ priority.asc, table[:created_at].asc, table[:id].asc ]
    end
  end

  def searched_scope
    scope = filtered_scope
    return scope if query.empty?

    tickets = @scope.klass.arel_table
    equipment = @scope.klass.reflect_on_association(:equipment).klass.arel_table
    pattern = "%#{ActiveRecord::Base.sanitize_sql_like(query.downcase, '!')}%"
    matches = [ tickets[:title], equipment[:name], equipment[:asset_identifier] ].map do |column|
      Arel::Nodes::NamedFunction.new("LOWER", [ column ]).matches(pattern, "!", true)
    end.reduce(&:or)
    if query.match?(/\A#?[0-9]{1,19}\z/) && query.delete_prefix("#").to_i <= 9_223_372_036_854_775_807
      matches = matches.or(tickets[:id].eq(query.delete_prefix("#").to_i))
    end
    scope.left_joins(:equipment).where(matches)
  end

  def page_rows
    @page_rows ||= searched_scope.reorder(*ordering)
      .offset((page - 1) * PAGE_SIZE).limit(PAGE_SIZE + 1).to_a
  end
end
