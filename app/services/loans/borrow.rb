module Loans
  # FR-5 borrow: creates the book's active loan (ADR-0002).
  # The book row lock serializes concurrent borrows, returns and deletes of the same book;
  # the database constraints (INV-1) are the final safeguard.
  class Borrow
    def self.call(...)
      new(...).call
    end

    def initialize(serial_number:, card_number:, borrowed_on: nil)
      @serial_number = serial_number
      @card_number = card_number
      @borrowed_on = borrowed_on
    end

    def call
      Book.transaction do
        book = Book.kept.lock.find_by!(serial_number: @serial_number)
        borrowed_on = StaffDate.parse!(:borrowed_on, @borrowed_on)
        reader = find_reader
        raise AlreadyBorrowed, "Book #{@serial_number} is already borrowed" if book.active_loan

        book.loans.create!(reader:, borrowed_at: borrowed_at(book, reader, borrowed_on))
        book
      end
    rescue ActiveRecord::ExclusionViolation, ActiveRecord::RecordNotUnique
      raise AlreadyBorrowed, "Book #{@serial_number} is already borrowed"
    end

    private

    def find_reader
      StaffDate.invalid!(:card_number, "is required") if @card_number.blank?
      Reader.find_by(card_number: @card_number.to_s) || StaffDate.invalid!(:card_number, "does not match any reader")
    end

    def borrowed_at(book, reader, date)
      return Time.current unless date

      time_zone = reader.time_zone
      StaffDate.ensure_not_future!(:borrowed_on, date, time_zone)
      start = StaffDate.midnight(date, time_zone)
      last_return = Loan.where(book:).maximum(:returned_at)
      return start if last_return.nil? || last_return <= start

      # OQ-07d option A: on the day of the previous return, start at that return time.
      last_return_day = StaffDate.local_date(last_return, time_zone)
      return last_return if last_return_day == date

      StaffDate.invalid!(:borrowed_on, "overlaps an earlier loan of this book (returned on #{last_return_day.iso8601})")
    end
  end
end
