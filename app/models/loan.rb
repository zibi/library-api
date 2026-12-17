class Loan < ApplicationRecord
  LOAN_PERIOD_DAYS = 30

  belongs_to :book
  belongs_to :reader
  has_many :reminders, class_name: "LoanReminder", dependent: :destroy

  scope :active, -> { where(returned_at: nil) }

  before_validation :assign_due_on, if: -> { due_on.nil? && borrowed_at && reader }

  validates :borrowed_at, :due_on, presence: true
  validate :returned_not_before_borrowed
  validate :no_overlap_with_other_loans

  # INV-2: the reader-local calendar date of the borrow, plus 30 days.
  def self.due_on_for(borrowed_at, time_zone)
    borrowed_at.in_time_zone(time_zone).to_date + LOAN_PERIOD_DAYS
  end

  def active?
    returned_at.nil?
  end

  private

  def assign_due_on
    self.due_on = self.class.due_on_for(borrowed_at, reader.time_zone)
  end

  def returned_not_before_borrowed
    return unless returned_at && borrowed_at && returned_at < borrowed_at

    errors.add(:returned_at, "must not be earlier than the borrow date")
  end

  # INV-1, same half-open range semantics as the exclusion constraint: [borrowed_at, returned_at).
  def no_overlap_with_other_loans
    return unless book_id && borrowed_at

    others = Loan.where(book_id:).where.not(id:).where("returned_at IS NULL OR returned_at > ?", borrowed_at)
    others = others.where(borrowed_at: ...returned_at) if returned_at
    errors.add(:base, "overlaps another loan of this book") if others.exists?
  end
end
