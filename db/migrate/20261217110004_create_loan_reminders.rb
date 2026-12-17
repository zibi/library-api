class CreateLoanReminders < ActiveRecord::Migration[8.1]
  def change
    create_table :loan_reminders do |t|
      t.references :loan, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.string :kind, null: false
      t.datetime :sent_at, null: false
      t.timestamps
    end

    # At most one reminder of each kind per loan: sending is idempotent (AC-6.3, ADR-0003).
    add_index :loan_reminders, [ :loan_id, :kind ], unique: true
    add_check_constraint :loan_reminders, "kind IN ('due_soon', 'due_today')", name: "loan_reminders_kind_known"
  end
end
