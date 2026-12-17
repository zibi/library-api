class Reader < ApplicationRecord
  include SixDigitIdentifier

  six_digit_identifier :card_number, sequence: "reader_card_seq"

  has_many :loans, dependent: :restrict_with_exception

  normalizes :full_name, with: ->(value) { value.strip }
  normalizes :email, with: ->(value) { value.strip.downcase }
  # OQ-08a/OQ-08c: missing, null or blank → the system time zone, copied onto the reader.
  # The default covers an attribute that is never assigned; normalizes covers nil/blank assignments.
  attribute :time_zone, :string, default: -> { Reader.system_time_zone }
  normalizes :time_zone, with: ->(value) { value.to_s.strip.presence || Reader.system_time_zone }, apply_to_nil: true

  validates :full_name, presence: true
  validates :email, presence: true, format: { with: URI::MailTo::EMAIL_REGEXP }, uniqueness: { case_sensitive: false }
  validates :time_zone, inclusion: { in: ->(_) { TZInfo::Timezone.all_identifiers }, message: "is not a valid IANA time zone" }

  # Business key in URLs (OQ-04).
  def to_param
    card_number
  end

  # The application time zone (config.time_zone, UTC per NFR-10) as an IANA identifier.
  def self.system_time_zone
    Time.zone_default.tzinfo.identifier
  end
end
