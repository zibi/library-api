class Reader < ApplicationRecord
  include SixDigitIdentifier

  six_digit_identifier :card_number, sequence: "reader_card_seq"

  has_many :loans, dependent: :restrict_with_exception

  normalizes :full_name, with: ->(value) { value.strip }
  normalizes :email, with: ->(value) { value.strip.downcase }
  # OQ-08a/OQ-08c: missing, null or blank → the system time zone, copied onto the reader.
  # The default covers an attribute that is never assigned; normalizes covers nil/blank assignments.
  attribute :time_zone, :string, default: -> { Reader.system_time_zone }
  # OQ-08d: aliases (US/Eastern) are stored as their canonical name (America/New_York).
  normalizes :time_zone, with: ->(value) { Reader.canonical_time_zone(value.to_s.strip.presence || Reader.system_time_zone) },
                         apply_to_nil: true

  validates :full_name, presence: true
  validates :email, presence: true, format: { with: URI::MailTo::EMAIL_REGEXP }, uniqueness: { case_sensitive: false }
  # INV-5: only canonical names; every one is usable in PostgreSQL's AT TIME ZONE (checked in reader_spec).
  validates :time_zone, inclusion: { in: ->(_) { Reader.valid_time_zones }, message: "is not a valid IANA time zone" }

  # Business key in URLs (OQ-04).
  def to_param
    card_number
  end

  def self.valid_time_zones
    TZInfo::Timezone.all_data_zone_identifiers
  end

  # The canonical IANA name, or the value unchanged when it is not a known name (validation rejects it).
  def self.canonical_time_zone(name)
    TZInfo::Timezone.get(name).canonical_identifier
  rescue TZInfo::InvalidTimezoneIdentifier
    name
  end

  # The application time zone (config.time_zone, UTC per NFR-10) as an IANA identifier.
  def self.system_time_zone
    Time.zone_default.tzinfo.identifier
  end
end
