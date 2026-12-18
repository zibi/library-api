require "rails_helper"

# FR-8: emails are logged and previewable, never really sent (ADR-0005).
RSpec.describe LoanMailer do
  let(:reader) { build(:reader, full_name: "Ada Lovelace", email: "ada@example.com") }
  let(:book) { build(:book, serial_number: "000123", title: "Dune", author: "Frank Herbert") }
  let(:loan) { build(:loan, book:, reader:, due_on: Date.new(2027, 1, 16)) }

  shared_examples "a loan reminder" do
    it "is addressed to the reader from the library" do
      expect(mail.to).to eq([ "ada@example.com" ])
      expect(mail.from).to eq([ "library@example.com" ])
    end

    it "AC-8.2 names the reader, the book and the due date in both parts" do
      expect(mail.parts.map(&:mime_type)).to contain_exactly("text/plain", "text/html")
      mail.parts.each do |part|
        body = part.body.decoded
        expect(body).to include("Ada Lovelace", "Dune", "Frank Herbert", "000123", "Saturday, 16 January 2027")
      end
    end
  end

  describe "#due_soon (FR-6)" do
    subject(:mail) { described_class.with(loan:).due_soon }

    it_behaves_like "a loan reminder"

    it "says the book is due in 3 days" do
      expect(mail.subject).to eq(%(Reminder: "Dune" is due on 16 January 2027))
      expect(mail.text_part.body.decoded).to include("due in 3 days")
    end
  end

  describe "#due_today (FR-7)" do
    subject(:mail) { described_class.with(loan:).due_today }

    it_behaves_like "a loan reminder"

    it "says the book is due today" do
      expect(mail.subject).to eq(%(Due today: please return "Dune"))
      expect(mail.text_part.body.decoded).to include("due today")
    end
  end
end
