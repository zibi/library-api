require "rails_helper"

RSpec.describe Loan do
  describe "due_on (INV-2: reader-local calendar date + 30 days)" do
    it "uses the reader's time zone when it is already the next day there" do
      reader = create(:reader, time_zone: "Europe/Warsaw")
      loan = create(:loan, reader:, borrowed_at: Time.utc(2026, 12, 17, 23, 30))
      expect(loan.due_on).to eq(Date.new(2027, 1, 17))
    end

    it "uses the reader's time zone when it is still the previous day there" do
      reader = create(:reader, time_zone: "America/Los_Angeles")
      loan = create(:loan, reader:, borrowed_at: Time.utc(2026, 12, 18, 3, 0))
      expect(loan.due_on).to eq(Date.new(2027, 1, 16))
    end
  end

  describe ".active" do
    it "returns loans that are not returned" do
      active = create(:loan)
      create(:loan, :returned)
      expect(described_class.active).to contain_exactly(active)
    end
  end

  describe "returned_at" do
    it "may not be earlier than borrowed_at (OQ-07b)" do
      loan = build(:loan, borrowed_at: 2.days.ago, returned_at: 3.days.ago)
      expect(loan).not_to be_valid
      expect(loan.errors[:returned_at]).to include("must not be earlier than the borrow date")
    end

    it "is rejected by the database when earlier than borrowed_at" do
      loan = create(:loan, borrowed_at: 2.days.ago)
      expect { loan.update_column(:returned_at, 3.days.ago) }.to raise_error(ActiveRecord::CheckViolation)
    end
  end

  describe "INV-1: loans of one book never overlap" do
    let(:book) { create(:book) }

    it "rejects a second active loan (validation)" do
      create(:loan, book:)
      loan = build(:loan, book:)
      expect(loan).not_to be_valid
      expect(loan.errors[:base]).to include("overlaps another loan of this book")
    end

    it "rejects a backdated loan overlapping a returned one (validation)" do
      create(:loan, book:, borrowed_at: 10.days.ago, returned_at: 5.days.ago)
      expect(build(:loan, book:, borrowed_at: 7.days.ago, returned_at: 6.days.ago)).not_to be_valid
    end

    it "allows a loan starting exactly when the previous one ended" do
      previous = create(:loan, book:, borrowed_at: 10.days.ago, returned_at: 5.days.ago)
      expect(build(:loan, book:, borrowed_at: previous.returned_at)).to be_valid
    end

    it "enforces a single active loan in the database" do
      create(:loan, book:)
      duplicate = build(:loan, book:, due_on: 30.days.from_now.to_date)
      # Both the exclusion constraint and the partial unique index guard this; PostgreSQL reports whichever it checks first.
      expect { duplicate.save(validate: false) }.to raise_error(
        satisfy { |e| e.is_a?(ActiveRecord::ExclusionViolation) || e.is_a?(ActiveRecord::RecordNotUnique) }
      )
    end

    it "enforces no overlap in the database" do
      create(:loan, book:, borrowed_at: 10.days.ago, returned_at: 5.days.ago)
      overlapping = build(:loan, book:, borrowed_at: 7.days.ago, returned_at: 6.days.ago, due_on: 23.days.from_now.to_date)
      expect { overlapping.save(validate: false) }.to raise_error(ActiveRecord::ExclusionViolation)
    end
  end
end
