module BookSerializer
  module_function

  # List item (FR-3). Pass `active_loan` when it is already loaded another way.
  def summary(book, active_loan: book.active_loan)
    {
      serial_number: book.serial_number,
      title: book.title,
      author: book.author,
      status: active_loan ? "borrowed" : "available",
      due_on: active_loan&.due_on
    }
  end

  # Details with full history, newest first (FR-4). Expects `loans: :reader` preloaded.
  def detail(book)
    loans = book.loans.to_a
    current = loans.find(&:active?)

    summary(book, active_loan: current).merge(
      current_loan: current && LoanSerializer.call(current),
      loans: loans.map { |loan| LoanSerializer.call(loan) }
    )
  end
end
