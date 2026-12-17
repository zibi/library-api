FactoryBot.define do
  factory :reader do
    sequence(:card_number) { |n| format("%06d", 900_000 + n) }
    full_name { "Ada Lovelace" }
    sequence(:email) { |n| "reader#{n}@example.com" }
    time_zone { "Europe/Warsaw" }
  end
end
