# Hourly (config/recurring.yml): sends due-soon / due-today reminders (FR-6, FR-7, ADR-0003).
class DispatchDueRemindersJob < ApplicationJob
  queue_as :default

  def perform
    Reminders::DispatchDue.call(now: Time.current)
  end
end
