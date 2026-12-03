class MaintenanceTicketsController < ApplicationController
  STATUSES_BEFORE_REPAIR = MaintenanceTicket::STATUSES_BEFORE_REPAIR
  TICKET_ACTION_PARTIALS = {
    "technician" => %w[repair_record_form].freeze
  }.freeze

  before_action :authenticate_user!
  helper_method :status_options_for

  def index
    @maintenance_tickets = ticket_scope.order(created_at: :desc)
    @empty_state_message =
      current_user&.technician? ? "You have no tickets to work on." : "No issues have been reported."
  end

  def new
    @maintenance_ticket = MaintenanceTicket.new(equipment_id: params[:equipment_id])
  end

  def create
    @maintenance_ticket = MaintenanceTicket.new(ticket_params)
    @maintenance_ticket.status = "submitted"
    @maintenance_ticket.reporter = current_user

    if @maintenance_ticket.save
      redirect_to @maintenance_ticket,
                  notice: "Maintenance ticket created successfully."
    else
      render :new, status: :unprocessable_entity
    end
  end

  def show
    @maintenance_ticket = MaintenanceTicket.find(params[:id])
    normalize_status_for_repair_records(@maintenance_ticket)
    prepare_ticket_details
    @confirm_closure = params[:status] == "closed" &&
                        params[:confirming_closure] == "true" &&
                        status_options_for(current_user, @maintenance_ticket).include?("closed")
    prepare_repair_record_editor
  end

  def update_priority
    @maintenance_ticket = MaintenanceTicket.find(params[:id])
    authorize @maintenance_ticket, :update_priority?

    if @maintenance_ticket.update(priority_params)
      redirect_to maintenance_ticket_path(@maintenance_ticket),
                  status: :see_other,
                  flash: { priority_update: "Ticket priority updated successfully." }
    else
      # Rebuild the detail page without show's status-normalization side effect.
      prepare_ticket_details
      render :show, status: :unprocessable_entity
    end
  rescue Pundit::NotAuthorizedError
    render plain: "You are not allowed to update ticket priority.", status: :forbidden
  end

  def update_assignment
    @maintenance_ticket = MaintenanceTicket.find(params[:id])
    authorize @maintenance_ticket, :update_assignment?

    if @maintenance_ticket.update_assignment(assignment_params[:assigned_technician_id])
      redirect_to maintenance_ticket_path(@maintenance_ticket),
                  status: :see_other,
                  flash: { technician_assignment: "Ticket technician assignment updated successfully." }
    else
      # Keep the persisted selection/status visible while retaining validation feedback.
      assignment_errors = @maintenance_ticket.errors.dup
      @maintenance_ticket.reload
      @maintenance_ticket.errors.merge!(assignment_errors)
      # Rebuild the detail page without show's status-normalization side effect.
      prepare_ticket_details
      render :show, status: :unprocessable_entity
    end
  rescue Pundit::NotAuthorizedError
    render plain: "You are not allowed to change ticket assignments.", status: :forbidden
  end

  def update_status
    ticket = MaintenanceTicket.find(params[:id])
    requested_status = params[:status]
    # Closing a repaired ticket requires the dedicated verification workflow
    # so that the action is authorized and recorded in the audit history.
    if requested_status == "closed" && ticket.repair_records.exists?
      redirect_to maintenance_ticket_path(ticket),
              alert: "Use Verify to close a repaired ticket.",
              status: :see_other
      return
    end

    unless status_options_for(current_user, ticket).include?(requested_status)
      alert_message =
        if current_user&.role == "reporter" && ticket.reporter_id != current_user.id
          "You can only update the status of tickets you reported."
        else
          "You are not allowed to set this status."
        end
      redirect_to maintenance_ticket_path(ticket),
                  alert: alert_message
      return
    end

    if requested_status == "closed" && params[:confirm_closure] != "1"
      redirect_to maintenance_ticket_path(
        ticket,
        status: "closed",
        confirming_closure: "true"
      ),
                  alert: "Closing this ticket cannot be undone. Confirm closure to continue."
      return
    end

    previous_status = ticket.status
    if requested_status == previous_status
      redirect_to maintenance_ticket_path(ticket)
      return
    end

    if ticket.update(status: requested_status)
      redirect_to maintenance_ticket_path(ticket),
                  flash: {
                    status_update: "Moved status from #{previous_status.humanize} to #{requested_status.humanize}"
                  }
    else
      redirect_to maintenance_ticket_path(ticket),
                  alert: ticket.errors.full_messages.to_sentence
    end
  end

  def status_options_for(user, ticket)
    MaintenanceTicket.status_options_for(user, ticket)
  end

  private

  def prepare_ticket_details
    @repair_records_order = params[:repair_records_order] == "desc" ? "desc" : "asc"
    @show_all_repair_records = params[:show_all_repair_records] == "true"
    @expand_repair_records = params[:expand_repair_records] == "true"
    if @maintenance_ticket.status == "closed"
      @ticket_action_partials = []
      @ticket_action_partials << "technician_assignment" if policy(@maintenance_ticket).update_assignment?
      return
    end

    @ticket_action_partials = TICKET_ACTION_PARTIALS.fetch(current_user.role, []).dup
    # Priority access includes Admins, so use the same policy as the endpoint.
    @ticket_action_partials.unshift("priority_update") if policy(@maintenance_ticket).update_priority?
    if policy(@maintenance_ticket).update_assignment?
      @ticket_action_partials.unshift("technician_assignment")
      @eligible_technicians = User.where(role: "technician").order(:name, :email, :id)
    end
    if current_user.technician? &&
       (@maintenance_ticket.assigned_technician_id != current_user.id ||
        !MaintenanceTicket::TECHNICIAN_EDITABLE_STATUSES.include?(@maintenance_ticket.status))
      @ticket_action_partials = []
    end
  end

  def priority_params
    # Require the nested priority payload; leave blank-value checks to the model.
    params.expect(maintenance_ticket: [ :priority ])
  end

  def assignment_params
    permitted = params.expect(maintenance_ticket: [ :assigned_technician_id ])
    # A missing field is malformed; an explicit nil or blank requests clearing.
    unless permitted.key?(:assigned_technician_id)
      raise ActionController::ParameterMissing, :assigned_technician_id
    end

    permitted
  end

  def normalize_status_for_repair_records(ticket)
    # Viewing history must not change a ticket on behalf of a former technician.
    return if current_user.technician? && ticket.assigned_technician_id != current_user.id
    return unless ticket.repair_records.exists?
    return unless STATUSES_BEFORE_REPAIR.include?(ticket.status)

    ticket.update!(status: "in_progress")
  end

  def prepare_repair_record_editor
    return unless params[:edit_repair_record_id].present?

    unless current_user.technician? &&
           @maintenance_ticket.assigned_technician_id == current_user.id &&
           MaintenanceTicket::TECHNICIAN_EDITABLE_STATUSES.include?(@maintenance_ticket.status)
      redirect_to maintenance_ticket_path(@maintenance_ticket),
                  alert: "Only the assigned technician can edit repair records while the ticket is assigned or in progress."
      return
    end

    @repair_record = @maintenance_ticket.repair_records.find(params[:edit_repair_record_id])
  end


  def ticket_scope
    return MaintenanceTicket.none unless current_user
    return MaintenanceTicket.where(reporter: current_user) if current_user.reporter?

    return MaintenanceTicket.all unless current_user.technician?

    technician_ticket_scope
  end


  def technician_ticket_scope
    MaintenanceTicket.where(
      assigned_technician: current_user,
      status: MaintenanceTicket::TECHNICIAN_EDITABLE_STATUSES
    )
  end

  def ticket_params
    params.require(:maintenance_ticket).permit(
      :title,
      :description,
      :priority,
      :equipment_id
    )
  end
end
