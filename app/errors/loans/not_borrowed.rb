module Loans
  # OQ-11: returning a book that is not borrowed.
  class NotBorrowed < ConflictError; end
end
