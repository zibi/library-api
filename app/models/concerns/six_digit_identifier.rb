# Six-digit business identifiers (Book#serial_number, Reader#card_number).
# Leading zeros allowed (OQ-02). Supplied by staff, or generated from a
# PostgreSQL sequence when missing (OQ-03, OQ-03b), skipping taken values.
module SixDigitIdentifier
  extend ActiveSupport::Concern

  FORMAT = /\A[0-9]{6}\z/

  class_methods do
    def six_digit_identifier(attribute, sequence:)
      normalizes attribute, with: ->(value) { value.strip.presence }

      before_validation(on: :create) do
        generate_six_digit_identifier(attribute, sequence) if self[attribute].blank?
      end

      validates attribute, presence: true
      validates attribute, format: { with: FORMAT, message: "must be exactly six digits" },
                           uniqueness: true, allow_blank: true
    end
  end

  private

  def generate_six_digit_identifier(attribute, sequence)
    loop do
      candidate = format("%06d", self.class.connection.select_value("SELECT nextval('#{sequence}')"))
      next if self.class.exists?(attribute => candidate)

      self[attribute] = candidate
      break
    end
  rescue ActiveRecord::StatementInvalid => e
    raise unless e.cause.is_a?(PG::SequenceGeneratorLimitExceeded)

    errors.add(attribute, "no free numbers left")
    throw :abort
  end
end
