# Sample data for development and review. `docker compose up` runs this once, through
# `bin/rails db:prepare`, when it creates the database; restarts do not reseed. It is still
# idempotent for manual `bin/rails db:seed` runs: records are found or created, and loans
# are only added once.
#
# Loans go through the same services as the API (Loans::Borrow / Loans::Return), so the
# seeded data obeys the domain rules. Dates are relative to each reader's local "today",
# so a freshly seeded database always contains a loan due in 3 days and one due today
# (the reminders FR-6 / FR-7 pick them up on the next hourly run from 08:00 local time).

READERS = [
  { card_number: "200001", full_name: "Ada Lovelace", email: "ada.lovelace@example.com", time_zone: "Europe/Warsaw" },
  { card_number: "200002", full_name: "Grace Hopper", email: "grace.hopper@example.com", time_zone: "America/New_York" },
  { card_number: "200003", full_name: "Katherine Johnson", email: "katherine.johnson@example.com", time_zone: "Pacific/Auckland" },
  # No time zone given: gets the system time zone (OQ-08a).
  { card_number: "200004", full_name: "Alan Turing", email: "alan.turing@example.com" }
].freeze

BOOKS = [
  { serial_number: "100001", title: "Pride and Prejudice", author: "Jane Austen" },
  { serial_number: "100002", title: "Frankenstein", author: "Mary Shelley" },
  { serial_number: "100003", title: "Moby-Dick", author: "Herman Melville" },
  { serial_number: "100004", title: "The Count of Monte Cristo", author: "Alexandre Dumas" },
  { serial_number: "100005", title: "Crime and Punishment", author: "Fyodor Dostoevsky" },
  { serial_number: "100006", title: "War and Peace", author: "Leo Tolstoy" },
  { serial_number: "100007", title: "The Time Machine", author: "H. G. Wells" },
  { serial_number: "100008", title: "Dracula", author: "Bram Stoker" }
].freeze

readers = READERS.to_h do |attributes|
  reader = Reader.find_or_create_by!(card_number: attributes[:card_number]) { |r| r.assign_attributes(attributes) }
  [ reader.full_name.split.first.downcase.to_sym, reader ]
end
books = BOOKS.map { |attributes| Book.find_or_create_by!(serial_number: attributes[:serial_number]) { |b| b.assign_attributes(attributes) } }

if Loan.where(book: books).none?
  days_ago = ->(reader, days) { (Time.current.in_time_zone(reader.time_zone).to_date - days).iso8601 }
  borrow = ->(serial, reader, days) { Loans::Borrow.call(serial_number: serial, card_number: reader.card_number, borrowed_on: days_ago.(reader, days)) }
  give_back = ->(serial, reader, days) { Loans::Return.call(serial_number: serial, returned_on: days_ago.(reader, days)) }

  # Pride and Prejudice: one past loan, now borrowed again (history on GET /books/100001).
  borrow.("100001", readers[:grace], 60)
  give_back.("100001", readers[:grace], 45)
  borrow.("100001", readers[:ada], 5)

  # Frankenstein: due in 3 days → "due soon" reminder.
  borrow.("100002", readers[:ada], 27)

  # Moby-Dick: due today → "due today" reminder.
  borrow.("100003", readers[:katherine], 30)

  # The Count of Monte Cristo: borrowed and returned, available again.
  borrow.("100004", readers[:grace], 20)
  give_back.("100004", readers[:grace], 2)
end

puts "Seeds: #{Reader.count} readers, #{Book.kept.count} books, #{Loan.active.count} active loans"
