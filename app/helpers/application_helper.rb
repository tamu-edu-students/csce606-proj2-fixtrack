module ApplicationHelper
  def navbar_link_options(tab)
    current_controller = controller
    current_controller_path = current_controller&.controller_path
    current_action_name = current_controller&.action_name

    active = case tab
    when :maintenance_tickets
      current_controller_path == "maintenance_tickets" && !%w[new create].include?(current_action_name)
    when :equipment
      %w[equipment preventive_maintenance_schedules].include?(current_controller_path)
    when :report_problem
      current_controller_path == "maintenance_tickets" && %w[new create].include?(current_action_name)
    when :ticket_queue
      current_controller_path == "manager/maintenance_tickets"
    when :company_users
      current_controller_path == "users"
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
