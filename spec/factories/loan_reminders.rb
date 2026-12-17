FactoryBot.define do
  factory :loan_reminder do
    loan
    kind { "due_soon" }
    sent_at { Time.current }
  end
end
