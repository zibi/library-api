FactoryBot.define do
  factory :book do
    sequence(:serial_number) { |n| format("%06d", 900_000 + n) }
    title { "The Pragmatic Programmer" }
    author { "Andrew Hunt, David Thomas" }

    trait :deleted do
      deleted_at { Time.current }
    end
  end
end
