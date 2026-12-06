class EquipmentInspectionsController < ApplicationController
  before_action :authenticate_user!
  after_action :verify_authorized

  rescue_from Pundit::NotAuthorizedError do
    head :forbidden
  end

  rescue_from ActiveRecord::RecordNotFound do
    head :not_found
  end

  def create
    authorize EquipmentInspection
    @equipment = Equipment.find(params[:equipment_id])
    @inspection = @equipment.equipment_inspections.build(inspection_params)
    @inspection.inspector = current_user
    if @inspection.save
      redirect_to equipment_preventive_maintenance_schedules_path(@equipment), notice: "Inspection saved successfully.", status: :see_other
    else
      @schedules = @equipment.preventive_maintenance_schedules.order(:due_date, :id)
      @inspections = @equipment.equipment_inspections.includes(:inspector).order(created_at: :desc, id: :desc).limit(20)
      render "preventive_maintenance_schedules/index", status: :unprocessable_content
    end
  end

  private

  def inspection_params
    params.require(:equipment_inspection).permit(:notes, :meter_reading, :meter_unit, :next_pm_task, :next_pm_due_date, ratings: EquipmentInspection::ITEMS.keys)
  end
end
