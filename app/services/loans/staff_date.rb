module Loans
  # Dates staff may send with a borrow or return (OQ-07a/c/d/e).
  # A date means midnight in the reader's time zone; "today" is the reader's local today.
  module StaffDate
    FORMAT = /\A\d{4}-\d{2}-\d{2}\z/

    module_function

    # nil → nil (not provided: the caller uses now). Anything but a valid YYYY-MM-DD string → 422.
    def parse!(field, value)
      return if value.nil?
      invalid!(field, "must be a date in YYYY-MM-DD format") unless value.is_a?(String) && FORMAT.match?(value)

      Date.iso8601(value)
    rescue Date::Error
      invalid!(field, "must be a date in YYYY-MM-DD format")
    end

    def ensure_not_future!(field, date, time_zone)
      invalid!(field, "must not be in the future") if date > Time.current.in_time_zone(time_zone).to_date
    end

    def midnight(date, time_zone)
      date.in_time_zone(time_zone)
    end

    def local_date(time, time_zone)
      time.in_time_zone(time_zone).to_date
    end

    def invalid!(field, message)
      raise InvalidRequest.new({ field => [ message ] })
    end
  end
end
