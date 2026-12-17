class CreateBooks < ActiveRecord::Migration[8.1]
  def change
    create_table :books do |t|
      t.string :serial_number, null: false, limit: 6
      t.string :title, null: false
      t.string :author, null: false
      t.datetime :deleted_at
      t.timestamps
    end

    # Unique across all books, deleted ones included: serial numbers are never reused (OQ-23).
    add_index :books, :serial_number, unique: true
    add_check_constraint :books, "serial_number ~ '^[0-9]{6}$'", name: "books_serial_number_six_digits"
    add_check_constraint :books, "btrim(title) <> ''", name: "books_title_present"
    add_check_constraint :books, "btrim(author) <> ''", name: "books_author_present"

    # Source for generated serial numbers (OQ-03, DEF OQ-03c).
    reversible do |dir|
      dir.up { execute "CREATE SEQUENCE book_serial_seq MINVALUE 1 MAXVALUE 999999 NO CYCLE" }
      dir.down { execute "DROP SEQUENCE book_serial_seq" }
    end
  end
end
