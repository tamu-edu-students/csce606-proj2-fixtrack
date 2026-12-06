class EquipmentInspection < ApplicationRecord
  ITEMS = {
    "exterior" => "Overall exterior condition",
    "interior" => "Interior / operator compartment condition",
    "horn" => "Horn / audible warning devices",
    "lights" => "Work lights / headlights",
    "turn_signals" => "Turn signals",
    "brake_lights" => "Brake lights",
    "brakes" => "Service / parking brakes",
    "steering" => "Steering / travel controls",
    "emergency_stop" => "Emergency stop buttons",
    "guards" => "Guards, barriers, and safety interlocks",
    "electrical" => "Cables, connectors, and electrical enclosures",
    "leaks" => "Hydraulic / pneumatic lines and visible leaks",
    "fluid_levels" => "Fluid levels (oil, coolant, hydraulic fluid, as applicable)",
    "wheels" => "Wheels, tires, rails, and travel path",
    "handling" => "Forks, gripper, shuttle, or load-handling attachment",
    "sensors" => "Sensors / warning indicators",
    "labels" => "Safety labels and identification plates",
    "housekeeping" => "Cleanliness, obstructions, and loose components"
  }.freeze
  RATINGS = { "good" => "Good", "attention" => "Needs attention", "urgent" => "Urgent work required", "na" => "Not applicable" }.freeze
  METER_UNITS = { "hours" => "Operating hours", "miles" => "Miles", "km" => "Kilometers", "cycles" => "Cycles" }.freeze

  belongs_to :equipment
  belongs_to :inspector, class_name: "User"
  validates :notes, length: { maximum: 5000 }
  validates :meter_reading, numericality: { greater_than_or_equal_to: 0, less_than: 10_000_000_000_000 }, allow_nil: true
  validates :meter_unit, inclusion: { in: METER_UNITS.keys }, allow_blank: true
  validates :next_pm_task, length: { maximum: 2000 }
  normalizes :next_pm_task, with: ->(value) { value.strip }
  validate :meter_has_reading_and_unit
  validate :next_pm_is_complete, on: :create
  validate :complete_ratings
  validate :findings_explained

  def urgent?
    ratings.is_a?(Hash) && ratings.value?("urgent")
  end

  private

  def meter_has_reading_and_unit
    errors.add(:meter_unit, "is required with a meter reading") if meter_reading.present? && meter_unit.blank?
    errors.add(:meter_reading, "is required with a meter unit") if meter_unit.present? && meter_reading.nil?
  end

  def next_pm_is_complete
    return if next_pm_task.blank? && next_pm_due_date.blank? && next_pm_due_date_before_type_cast.blank?

    errors.add(:next_pm_task, "is required for a proposal") if next_pm_task.blank?
    if next_pm_due_date.blank? || next_pm_due_date <= Date.current
      errors.add(:next_pm_due_date, "must be a valid date after today")
    end
  end

  def complete_ratings
    unless ratings.is_a?(Hash) && ratings.keys.sort == ITEMS.keys.sort && ratings.values.all? { |value| RATINGS.key?(value) }
      errors.add(:ratings, "must include one valid choice for every checklist item")
    end
  end

  def findings_explained
    if ratings.is_a?(Hash) && ratings.values.any? { |value| %w[attention urgent].include?(value) } && notes.blank?
      errors.add(:notes, "must explain items needing attention or urgent work")
    end
  end
end
