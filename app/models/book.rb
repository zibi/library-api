class Book < ApplicationRecord
  include SixDigitIdentifier

  STATUSES = %w[available borrowed].freeze

  six_digit_identifier :serial_number, sequence: "book_serial_seq"

  # Full history, newest first (AC-4.3). Never destroyed: books are soft-deleted (ADR-0007).
  has_many :loans, -> { order(borrowed_at: :desc) }, inverse_of: :book, dependent: :restrict_with_exception
  has_one :active_loan, -> { active }, class_name: "Loan", inverse_of: :book

  normalizes :title, :author, with: ->(value) { value.strip }

  validates :title, :author, presence: true

  scope :kept, -> { where(deleted_at: nil) }
  scope :with_status, ->(status) {
    case status
    when "borrowed" then where.associated(:active_loan)
    when "available" then where.missing(:active_loan)
    else all
    end
  }

  # INV-3: derived from loans, never stored.
  def status
    active_loan ? "borrowed" : "available"
  end

  # Business key in URLs (OQ-04).
  def to_param
    serial_number
  end

  def borrowed?
    status == "borrowed"
  end
end
