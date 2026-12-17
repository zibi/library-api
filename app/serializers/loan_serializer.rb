module LoanSerializer
  module_function

  def call(loan)
    {
      borrowed_at: loan.borrowed_at,
      due_on: loan.due_on,
      returned_at: loan.returned_at,
      reader: ReaderSerializer.in_loan(loan.reader)
    }
  end
end
