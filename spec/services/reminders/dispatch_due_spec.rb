require "rails_helper"

# FR-6 / FR-7: reminders in each reader's local time, from 08:00 (DEF OQ-09), sent at most once.
RSpec.describe Reminders::DispatchDue do
  let(:due_on) { Date.new(2027, 1, 16) } # D
  let(:reader) { create(:reader, time_zone: "Europe/Warsaw") }
  let!(:loan) { create(:loan, reader:, borrowed_at: Time.utc(2026, 12, 17, 9), due_on:) }

  def dispatch_at(local_time, zone: "Europe/Warsaw")
    described_class.call(now: ActiveSupport::TimeZone[zone].parse(local_time))
  end

  def expect_mail(kind, for_loan: loan)
    have_enqueued_mail(LoanMailer, kind).with(params: { loan: for_loan }, args: [])
  end

  describe "a reader registered with an IANA alias (INV-5, OQ-08d)" do
    it "still sends reminders to every reader" do
      other = create(:loan, reader: create(:reader, time_zone: "US/Eastern"), borrowed_at: Time.utc(2026, 12, 17, 9), due_on:)

      # 15:00 in Warsaw is 09:00 in New York: past 08:00 for both readers.
      expect { dispatch_at("2027-01-13 15:00") }
        .to expect_mail(:due_soon).and expect_mail(:due_soon, for_loan: other)
    end
  end

  describe "due soon (FR-6)" do
    it "sends nothing on D-4" do
      expect { dispatch_at("2027-01-12 12:00") }.not_to have_enqueued_mail
    end

    it "sends nothing on D-3 before 08:00 local time" do
      expect { dispatch_at("2027-01-13 07:59") }.not_to have_enqueued_mail
    end

    it "AC-6.1 sends the reminder on D-3 from 08:00 local time" do
      expect { dispatch_at("2027-01-13 08:00") }.to expect_mail(:due_soon)

      reminder = LoanReminder.sole
      expect(reminder).to have_attributes(loan:, kind: "due_soon", sent_at: Time.utc(2027, 1, 13, 7, 0))
    end

    it "AC-6.3 does not send it twice" do
      dispatch_at("2027-01-13 08:00")

      expect { dispatch_at("2027-01-13 09:00") }.not_to have_enqueued_mail
      expect { dispatch_at("2027-01-14 09:00") }.not_to have_enqueued_mail
      expect(LoanReminder.count).to eq(1)
    end

    it "AC-6.4 catches up on D-1 when D-3 was missed" do
      expect { dispatch_at("2027-01-15 10:00") }.to expect_mail(:due_soon)
    end

    it "AC-6.2 sends nothing for a returned loan" do
      loan.update!(returned_at: Time.utc(2027, 1, 10, 12))

      expect { dispatch_at("2027-01-13 08:00") }.not_to have_enqueued_mail
    end
  end

  describe "due today (FR-7)" do
    it "AC-7.1 sends the reminder on D from 08:00 local time" do
      dispatch_at("2027-01-13 08:00")

      expect { dispatch_at("2027-01-16 07:59") }.not_to have_enqueued_mail
      expect { dispatch_at("2027-01-16 08:00") }.to expect_mail(:due_today)
      expect(LoanReminder.pluck(:kind)).to contain_exactly("due_soon", "due_today")
    end

    it "AC-7.2 sends only due_today when both are pending on D" do
      expect { dispatch_at("2027-01-16 08:00") }
        .to expect_mail(:due_today).and(not_have_enqueued_mail(LoanMailer, :due_soon))
    end

    it "AC-7.1 does not send it twice" do
      dispatch_at("2027-01-16 08:00")

      expect { dispatch_at("2027-01-16 15:00") }.not_to have_enqueued_mail
    end

    it "AC-7.3 sends nothing after the due date" do
      expect { dispatch_at("2027-01-17 08:00") }.not_to have_enqueued_mail
    end
  end

  describe "reader time zones (OQ-08)" do
    it "uses each reader's own local date and time at the same instant" do
      auckland = create(:reader, time_zone: "Pacific/Auckland")
      auckland_loan = create(:loan, reader: auckland, borrowed_at: Time.utc(2026, 12, 16, 20), due_on:)
      los_angeles = create(:reader, time_zone: "America/Los_Angeles")
      create(:loan, reader: los_angeles, borrowed_at: Time.utc(2026, 12, 17, 20), due_on:)

      # 19:30 UTC on 2027-01-12: 08:30 on D-3 in Auckland, 11:30 on D-4 in Los Angeles, 20:30 on D-4 in Warsaw.
      expect { described_class.call(now: Time.utc(2027, 1, 12, 19, 30)) }
        .to have_enqueued_mail(LoanMailer, :due_soon).with(params: { loan: auckland_loan }, args: []).exactly(:once)
      expect(LoanReminder.sole.loan).to eq(auckland_loan)
    end
  end
end
