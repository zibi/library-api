# Development: http://localhost:3000/rails/mailers/loan_mailer (ADR-0005).
# Built from unsaved sample records, so previews work on an empty database.
class LoanMailerPreview < ActionMailer::Preview
  def due_soon
    LoanMailer.with(loan: sample_loan(due_on: Date.current + 3)).due_soon
  end

  def due_today
    LoanMailer.with(loan: sample_loan(due_on: Date.current)).due_today
  end

  private

  def sample_loan(due_on:)
    Loan.new(
      book: Book.new(serial_number: "000123", title: "Dune", author: "Frank Herbert"),
      reader: Reader.new(card_number: "004211", full_name: "Ada Lovelace", email: "ada@example.com"),
      borrowed_at: (due_on - Loan::LOAN_PERIOD_DAYS).beginning_of_day,
      due_on:
    )
  end
end
