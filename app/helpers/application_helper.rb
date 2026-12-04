module ApplicationHelper
  def navbar_link_options(tab)
    active = case tab
    when :maintenance_tickets
      controller_path == "maintenance_tickets" && !%w[new create].include?(action_name)
    when :equipment
      %w[equipment preventive_maintenance_schedules].include?(controller_path)
    when :report_problem
      controller_path == "maintenance_tickets" && %w[new create].include?(action_name)
    when :ticket_queue
      controller_path == "manager/maintenance_tickets"
    when :company_users
      controller_path == "users"
    else
      false
    end

    {
      class: [ "nav-link", ("active" if active) ].compact.join(" "),
      aria: { current: ("page" if active) }
    }
  end

  def manager_ticket_queue_access?
    user = current_user if respond_to?(:current_user)
    ManagerTicketQueuePolicy.new(user, :manager_ticket_queue).index?
  end

  def user_management_access?
    user = current_user if respond_to?(:current_user)
    UserPolicy.new(user, User).index?
  end
end
