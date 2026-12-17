module Books
  # Soft delete (ADR-0007). The row lock serializes this with a concurrent borrow of the same book.
  class Destroy
    def self.call(serial_number:)
      Book.transaction do
        book = Book.kept.lock.find_by!(serial_number:)
        raise CurrentlyBorrowed, "Book #{serial_number} is borrowed and must be returned before it can be deleted" if book.active_loan

        book.update!(deleted_at: Time.current)
      end
    end
  end
end
