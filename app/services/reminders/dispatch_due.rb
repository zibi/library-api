module Reminders
  # FR-6 / FR-7, run hourly by DispatchDueRemindersJob (ADR-0003).
  #
  # For each active loan, works out the reader's local date and time in SQL. From 08:00 local
  # (DEF OQ-09) it records a reminder: `due_today` on the due date, `due_soon` from D-3 to D-1
  # (D-2 and D-1 catch up a missed D-3). The unique (loan_id, kind) index makes each reminder
  # at-most-once; only newly inserted rows enqueue an email. Insert and enqueue share one
  # transaction, so a failed enqueue rolls back and the next run retries.
  class DispatchDue
    SEND_FROM_LOCAL_HOUR = 8
    DUE_SOON_DAYS_BEFORE = 3

    SQL = <<~SQL.squish
      WITH due AS (
        SELECT loans.id AS loan_id,
               CASE WHEN clock.local_now::date = loans.due_on THEN 'due_today' ELSE 'due_soon' END AS kind
        FROM loans
        JOIN readers ON readers.id = loans.reader_id
        CROSS JOIN LATERAL (SELECT CAST(:now AS timestamptz) AT TIME ZONE readers.time_zone AS local_now) clock
        WHERE loans.returned_at IS NULL
          AND loans.due_on BETWEEN CAST(:utc_today AS date) - 1 AND CAST(:utc_today AS date) + :days_before + 1
          AND clock.local_now::time >= make_time(:hour, 0, 0)
          AND clock.local_now::date BETWEEN loans.due_on - :days_before AND loans.due_on
      )
      INSERT INTO loan_reminders (loan_id, kind, sent_at, created_at, updated_at)
      SELECT loan_id, kind, CAST(:now AS timestamptz), CAST(:now AS timestamptz), CAST(:now AS timestamptz) FROM due
      ON CONFLICT (loan_id, kind) DO NOTHING
      RETURNING loan_id, kind
    SQL
    # The due_on BETWEEN prefilter is sargable (index_active_loans_on_due_on): reader time zones
    # are at most about ±14 h from UTC, so the reader-local date is within a day of the UTC date.

    def self.call(now: Time.current)
      new(now).call
    end

    def initialize(now)
      @now = now.utc
    end

    # Returns the [loan, kind] pairs sent in this run.
    def call
      LoanReminder.transaction do
        sent = insert_due_reminders
        loans = Loan.includes(:book, :reader).where(id: sent.map(&:first)).index_by(&:id)
        sent.map do |loan_id, kind|
          loan = loans.fetch(loan_id)
          LoanMailer.with(loan:).public_send(kind).deliver_later
          [ loan, kind ]
        end
      end
    end

    private

    def insert_due_reminders
      sql = LoanReminder.sanitize_sql_array([
        SQL,
        { now: @now.iso8601(6), utc_today: @now.to_date.iso8601, days_before: DUE_SOON_DAYS_BEFORE, hour: SEND_FROM_LOCAL_HOUR }
      ])
      LoanReminder.connection.select_rows(sql, "Reminders::DispatchDue")
    end
  end
end
