# Return reminders (FR-6, FR-7). Content per AC-8.2; English (DEF OQ-16).
class LoanMailer < ApplicationMailer
  before_action :assign_loan

  def due_soon
    mail to: @reader.email, subject: %(Reminder: "#{@book.title}" is due on #{@loan.due_on.strftime('%-d %B %Y')})
  end

  def due_today
    mail to: @reader.email, subject: %(Due today: please return "#{@book.title}")
  end

  private

  def assign_loan
    @loan = params.fetch(:loan)
    @book = @loan.book
    @reader = @loan.reader
    @due_date = @loan.due_on.strftime("%A, %-d %B %Y")
  end
end
