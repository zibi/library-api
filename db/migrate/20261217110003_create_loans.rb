class CreateLoans < ActiveRecord::Migration[8.1]
  def change
    enable_extension "btree_gist"

    create_table :loans do |t|
      # ON DELETE RESTRICT (the default): books are soft-deleted, so history cannot be lost (ADR-0007).
      t.references :book, null: false, foreign_key: true, index: false
      t.references :reader, null: false, foreign_key: true
      t.datetime :borrowed_at, null: false
      t.date :due_on, null: false
      t.datetime :returned_at
      t.timestamps
    end

    # Fast lookup of a book's active loan; also one active loan per book.
    add_index :loans, :book_id, unique: true, where: "returned_at IS NULL", name: "index_loans_one_active_per_book"
    add_index :loans, [ :book_id, :borrowed_at ], order: { borrowed_at: :desc }, name: "index_loans_history"
    add_index :loans, :due_on, where: "returned_at IS NULL", name: "index_active_loans_on_due_on"

    add_check_constraint :loans, "returned_at IS NULL OR returned_at >= borrowed_at", name: "loans_returned_after_borrowed"
    # INV-1: loans of one book never overlap in time, including backdated ones (ADR-0002).
    add_exclusion_constraint :loans, "book_id WITH =, tstzrange(borrowed_at, returned_at, '[)') WITH &&",
                             using: :gist, name: "loans_no_overlap_per_book"
  end
end
