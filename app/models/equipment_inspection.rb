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
    "wheels" => "Wheels, tires, rails, and travel path",
    "handling" => "Forks, gripper, shuttle, or load-handling attachment",
    "sensors" => "Sensors / warning indicators",
    "labels" => "Safety labels and identification plates",
    "housekeeping" => "Cleanliness, obstructions, and loose components"
  }.freeze
  RATINGS = { "good" => "Good", "attention" => "Needs attention", "urgent" => "Urgent work required", "na" => "Not applicable" }.freeze

  belongs_to :equipment
  belongs_to :inspector, class_name: "User"
  validates :notes, length: { maximum: 5000 }
  validate :complete_ratings
  validate :findings_explained

  def urgent?
    ratings.is_a?(Hash) && ratings.value?("urgent")
  end

  private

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
