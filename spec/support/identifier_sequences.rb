# Sequences are not rolled back with the test transaction; restart them so
# examples that rely on generated numbers do not depend on run order.
RSpec.configure do |config|
  config.before do
    ActiveRecord::Base.connection.execute(
      "SELECT setval('book_serial_seq', 1, false), setval('reader_card_seq', 1, false)"
    )
  end
end
