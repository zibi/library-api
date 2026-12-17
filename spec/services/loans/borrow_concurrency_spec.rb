require "rails_helper"

# AC-5.7: INV-1 must hold when two borrow requests for the same book arrive at the same time.
# Runs outside the test transaction so the two threads use separate, really concurrent connections.
RSpec.describe Loans::Borrow, "concurrency" do
  self.use_transactional_tests = false

  after do
    LoanReminder.delete_all
    Loan.delete_all
    Book.delete_all
    Reader.delete_all
  end

  it "AC-5.7 lets exactly one of two simultaneous borrows succeed" do
    book = create(:book)
    readers = create_list(:reader, 2)
    start = Concurrent::CountDownLatch.new(1)

    threads = readers.map do |reader|
      Thread.new do
        ActiveRecord::Base.connection_pool.with_connection do
          start.wait
          described_class.call(serial_number: book.serial_number, card_number: reader.card_number)
          :borrowed
        rescue Loans::AlreadyBorrowed
          :conflict
        end
      end
    end
    start.count_down

    expect(threads.map(&:value)).to contain_exactly(:borrowed, :conflict)
    expect(Loan.where(book:).count).to eq(1)
  end
end
