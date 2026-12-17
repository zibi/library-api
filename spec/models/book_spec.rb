require "rails_helper"

RSpec.describe Book do
  it_behaves_like "a six-digit identifier", attribute: :serial_number, sequence: "book_serial_seq"

  describe "validations (AC-1.4)" do
    subject { build(:book) }

    it { is_expected.to validate_presence_of(:title) }
    it { is_expected.to validate_presence_of(:author) }

    it "strips surrounding whitespace from title and author" do
      book = build(:book, title: "  Dune ", author: " Frank Herbert  ")
      expect([ book.title, book.author ]).to eq([ "Dune", "Frank Herbert" ])
    end
  end

  describe "serial number uniqueness across deleted books (AC-1.3, OQ-23)" do
    it "rejects the serial number of a deleted book" do
      create(:book, :deleted, serial_number: "000555")
      expect(build(:book, serial_number: "000555")).not_to be_valid
    end

    it "never generates the serial number of a deleted book" do
      ActiveRecord::Base.connection.execute("SELECT setval('book_serial_seq', 9)")
      create(:book, :deleted, serial_number: "000010")
      expect(create(:book, serial_number: nil).serial_number).to eq("000011")
    end
  end

  describe ".kept (ADR-0007)" do
    it "excludes soft-deleted books" do
      kept = create(:book)
      create(:book, :deleted)
      expect(described_class.kept).to contain_exactly(kept)
    end
  end

  describe "#status (INV-3)" do
    let(:book) { create(:book) }

    it "is available without loans" do
      expect(book.status).to eq("available")
    end

    it "is borrowed with an active loan" do
      loan = create(:loan, book:)
      expect(book.reload.status).to eq("borrowed")
      expect(book.active_loan).to eq(loan)
    end

    it "is available when every loan is returned" do
      create(:loan, :returned, book:)
      expect(book.reload.status).to eq("available")
    end
  end

  describe ".with_status" do
    let!(:available) { create(:book) }
    let!(:borrowed) { create(:book).tap { |b| create(:loan, book: b) } }

    it "filters by status" do
      expect(described_class.with_status("available")).to contain_exactly(available)
      expect(described_class.with_status("borrowed")).to contain_exactly(borrowed)
    end
  end

  describe "database constraints (NFR-7)" do
    let(:book) { create(:book) }

    it "rejects a blank title" do
      expect { book.update_column(:title, "  ") }.to raise_error(ActiveRecord::CheckViolation)
    end

    it "rejects a blank author" do
      expect { book.update_column(:author, "") }.to raise_error(ActiveRecord::CheckViolation)
    end

    it "prevents a hard delete that would lose loan history (AC-2.2)" do
      create(:loan, :returned, book:)
      expect { book.delete }.to raise_error(ActiveRecord::InvalidForeignKey)
    end
  end
end
