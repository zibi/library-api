module Loans
  # FR-5 return: closes the book's active loan.
  class Return
    def self.call(...)
      new(...).call
    end

    def initialize(serial_number:, returned_on: nil)
      @serial_number = serial_number
      @returned_on = returned_on
    end

    def call
      Book.transaction do
        book = Book.kept.lock.find_by!(serial_number: @serial_number)
        returned_on = StaffDate.parse!(:returned_on, @returned_on)
        loan = book.active_loan
        raise NotBorrowed, "Book #{@serial_number} is not borrowed" unless loan

        loan.update!(returned_at: returned_at(loan, returned_on))
        book
      end
    end

    private

    def returned_at(loan, date)
      return Time.current unless date

      time_zone = loan.reader.time_zone
      StaffDate.ensure_not_future!(:returned_on, date, time_zone)
      midnight = StaffDate.midnight(date, time_zone)
      return midnight if midnight >= loan.borrowed_at

      # OQ-07d option A: a return dated on the borrow day is recorded at the borrow time.
      borrow_day = StaffDate.local_date(loan.borrowed_at, time_zone)
      return loan.borrowed_at if borrow_day == date

      StaffDate.invalid!(:returned_on, "must not be earlier than the borrow date (#{borrow_day.iso8601})")
    end
  end
end
