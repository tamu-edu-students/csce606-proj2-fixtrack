module MaintenanceTicketsHelper
  def maintenance_ticket_sort_header(column, label)
    active = @sort == column
    direction = active && @direction == "asc" ? "desc" : "asc"
    aria_sort = active ? (@direction == "asc" ? "ascending" : "descending") : nil
    sort_arrow = @direction == "asc" ? "↑" : "↓"
    link_label = active ? "#{label} #{sort_arrow}" : label

    tag.th(scope: "col", aria: { sort: aria_sort }) do
      link_to link_label,
              maintenance_tickets_path(
                sort: column,
                direction: direction,
                status_filter: @status_filter
              )
    end
  end
end
