require "marcel"

class Equipment < ApplicationRecord
  MAX_PHOTO_SIZE = 2.megabytes
  PHOTO_TYPES = %w[image/jpeg image/png image/webp].freeze
  has_many :maintenance_tickets, inverse_of: :equipment
  has_many :equipment_inspections, dependent: :restrict_with_error
  has_many :preventive_maintenance_schedules, inverse_of: :equipment, dependent: :restrict_with_error

  STATUSES = [ "Available", "Under Maintenance", "Out of Service" ].freeze

  normalizes :name, :asset_identifier, :location, with: ->(value) { value.strip }

  validates :name, :asset_identifier, :location, :status, presence: true
  validates :asset_identifier, uniqueness: true
  validates :status, inclusion: { in: STATUSES }
  normalizes :customer_name, with: ->(value) { value.strip }
  validates :customer_name, length: { maximum: 200 }
  # Require complete identification on user-facing saves, without preventing
  # legacy records from receiving operational status changes or repairs.
  validates :model_number, :serial_number, :equipment_year, presence: true, on: :equipment_details
  normalizes :model_number, :serial_number, with: ->(value) { value.strip }
  validates :model_number, :serial_number, length: { maximum: 100 }
  validates :equipment_year, numericality: { only_integer: true, greater_than_or_equal_to: 1900, less_than_or_equal_to: ->(_record) { Date.current.year + 1 } }, allow_nil: true
  validate :valid_equipment_photo

  # One bounded database-backed image survives Heroku's ephemeral filesystem.
  def photo=(upload)
    return if upload.blank?

    if upload.respond_to?(:read)
      self.photo_data = upload.read(MAX_PHOTO_SIZE + 1)
      self.photo_content_type = Marcel::MimeType.for(StringIO.new(photo_data))
    else
      self.photo_data = ""
      self.photo_content_type = "invalid"
    end
  end

  def photo?
    photo_data.present?
  end

  private def valid_equipment_photo
    return if photo_data.nil?

    errors.add(:photo, "must be a JPEG, PNG, or WebP image") unless PHOTO_TYPES.include?(photo_content_type) && photo_data.present?
    errors.add(:photo, "must be 2 MB or smaller") if photo_data.bytesize > MAX_PHOTO_SIZE
  end

  def self.search(query)
    term = query.to_s.strip
    return all if term.empty?

    pattern = "%#{sanitize_sql_like(term.downcase)}%"
    where("LOWER(name) LIKE :pattern ESCAPE '\\' OR LOWER(asset_identifier) LIKE :pattern ESCAPE '\\'", pattern: pattern)
  end
end
