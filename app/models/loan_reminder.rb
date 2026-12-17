class LoanReminder < ApplicationRecord
  KINDS = %w[due_soon due_today].freeze

  belongs_to :loan

  validates :kind, inclusion: { in: KINDS }
  validates :sent_at, presence: true
end
