module ReaderSerializer
  module_function

  def call(reader)
    { card_number: reader.card_number, full_name: reader.full_name, email: reader.email, time_zone: reader.time_zone }
  end

  # Reader data shown in loan history (DEF OQ-18).
  def in_loan(reader)
    call(reader).except(:time_zone)
  end
end
