module Loans
  # OQ-11: borrowing a book that is already borrowed (by anyone, including the same reader).
  class AlreadyBorrowed < ConflictError; end
end
