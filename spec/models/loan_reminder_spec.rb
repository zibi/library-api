require "rails_helper"

RSpec.describe LoanReminder do
  it "allows only the known kinds" do
    expect(build(:loan_reminder, kind: "overdue")).not_to be_valid
  end

  it "allows both kinds for one loan" do
    reminder = create(:loan_reminder, kind: "due_soon")
    expect(build(:loan_reminder, loan: reminder.loan, kind: "due_today")).to be_valid
  end

  it "is unique per loan and kind in the database (AC-6.3)" do
    reminder = create(:loan_reminder, kind: "due_soon")
    duplicate = build(:loan_reminder, loan: reminder.loan, kind: "due_soon")
    expect { duplicate.save(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
  end

  it "rejects an unknown kind in the database" do
    reminder = create(:loan_reminder)
    expect { reminder.update_column(:kind, "overdue") }.to raise_error(ActiveRecord::CheckViolation)
  end
end
