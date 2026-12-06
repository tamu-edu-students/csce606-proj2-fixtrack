class EquipmentController < ApplicationController
  before_action :authenticate_user!
  before_action :set_equipment, only: [ :show, :edit, :update, :confirm_destroy, :destroy, :lock, :photo ]

  after_action :verify_authorized

  rescue_from Pundit::NotAuthorizedError do
    head :forbidden
  end

  rescue_from ActiveRecord::RecordNotFound do
    render plain: "Equipment not found.", status: :not_found
  end

  def index
    authorize Equipment
    @query = params[:q].to_s.strip
    @equipment = Equipment.search(@query).select(Equipment.column_names - [ "photo_data" ]).order(:name, :id)
  end

  def show
    authorize @equipment
    @expand_open_repairs = params[:expand_open_repairs] == "true"
    @expand_closed_repairs = params[:expand_closed_repairs] == "true"
    @expand_rejected_repairs = params[:expand_rejected_repairs] == "true"
    @show_all_closed_tickets = params[:show_all_closed_tickets] == "true"
    tickets = MaintenanceTicket.includes(:assigned_technician, repair_records: :technician)
                               .where(equipment_id: @equipment.id)
                               .order(created_at: :desc, id: :desc)
                               .to_a
    @previous_maintenance_tickets = tickets.select { |ticket| ticket.status == "closed" }
                                            .sort_by { |ticket| [ ticket.updated_at, ticket.id ] }
                                            .reverse
    @rejected_maintenance_tickets = tickets.select { |ticket| ticket.status == "rejected" }
    @open_maintenance_tickets = tickets.select do |ticket|
      MaintenanceTicket::OUTSTANDING_STATUSES.include?(ticket.status)
    end
  end

  def new
    @equipment = Equipment.new
    authorize @equipment
  end

  def photo
    authorize @equipment, :show?
    return head :not_found unless @equipment.photo?

    response.headers["X-Content-Type-Options"] = "nosniff"
    response.headers["Cache-Control"] = "private, no-store"
    send_data @equipment.photo_data, type: @equipment.photo_content_type, disposition: "inline"
  end

  def create
    @equipment = Equipment.new(equipment_params)
    authorize @equipment
    if @equipment.save(context: :equipment_details)
      redirect_to equipment_path(@equipment), notice: "Equipment created successfully."
    else
      render :new, status: :unprocessable_content
    end
  end

  def edit
    authorize @equipment
  end

  def update
    authorize @equipment
    @equipment.assign_attributes(equipment_params)
    if @equipment.save(context: :equipment_details)
      redirect_to equipment_path(@equipment), notice: "Equipment updated successfully."
    else
      render :edit, status: :unprocessable_content
    end
  end

  def confirm_destroy
    authorize @equipment
  end

  def lock
    authorize @equipment
    if @equipment.update(status: "Out of Service")
      redirect_to equipment_path(@equipment), notice: "Equipment marked Do not operate (Out of Service).", status: :see_other
    else
      redirect_to equipment_path(@equipment), alert: @equipment.errors.full_messages.to_sentence, status: :see_other
    end
  end

  def destroy
    authorize @equipment
    if @equipment.destroy
      redirect_to equipment_index_path, notice: "Equipment removed successfully.", status: :see_other
    else
      redirect_to equipment_path(@equipment),
        alert: @equipment.errors.full_messages.to_sentence, status: :see_other
    end
  end

  private

  def set_equipment
    @equipment = Equipment.find(params[:id])
  end

  def equipment_params
    params.require(:equipment).permit(
      :name,
      :asset_identifier,
      :description,
      :location,
      :status,
      :manufacture_date,
      :customer_name,
      :model_number,
      :serial_number,
      :equipment_year,
      :photo,
      :specifications
    )
  end
end
