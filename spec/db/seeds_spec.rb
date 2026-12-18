require "rails_helper"

# db/seeds.rb runs on every `docker compose up` (NFR-3), so it must succeed repeatedly
# and leave the sample loans the README describes.
RSpec.describe "db/seeds.rb" do
  def load_seeds
    expect { load Rails.root.join("db/seeds.rb") }.to output(/Seeds:/).to_stdout
  end

  it "is idempotent" do
    load_seeds
    counts = [ Reader.count, Book.count, Loan.count ]
    load_seeds

    expect([ Reader.count, Book.count, Loan.count ]).to eq(counts)
    expect(counts).to eq([ 4, 8, 5 ])
  end

  it "leaves one loan due in 3 days and one due today, in the readers' local time" do
    load_seeds

    frankenstein = Book.find_by!(serial_number: "100002").active_loan
    moby_dick = Book.find_by!(serial_number: "100003").active_loan
    local_today = ->(loan) { Time.current.in_time_zone(loan.reader.time_zone).to_date }

    expect(frankenstein.due_on).to eq(local_today.(frankenstein) + 3)
    expect(moby_dick.due_on).to eq(local_today.(moby_dick))
  end

  it "keeps a borrowing history on Pride and Prejudice" do
    load_seeds

    loans = Book.find_by!(serial_number: "100001").loans
    expect(loans.size).to eq(2)
    expect(loans.first).to be_active
    expect(loans.last.returned_at).to be_present
  end
end
