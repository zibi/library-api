class CreateReaders < ActiveRecord::Migration[8.1]
  def change
    create_table :readers do |t|
      t.string :card_number, null: false, limit: 6
      t.string :full_name, null: false
      t.string :email, null: false
      t.string :time_zone, null: false
      t.timestamps
    end

    add_index :readers, :card_number, unique: true
    add_index :readers, "lower(email)", unique: true, name: "index_readers_on_lower_email"
    add_check_constraint :readers, "card_number ~ '^[0-9]{6}$'", name: "readers_card_number_six_digits"
    add_check_constraint :readers, "btrim(full_name) <> ''", name: "readers_full_name_present"

    # Source for generated card numbers (OQ-03b).
    reversible do |dir|
      dir.up { execute "CREATE SEQUENCE reader_card_seq MINVALUE 1 MAXVALUE 999999 NO CYCLE" }
      dir.down { execute "DROP SEQUENCE reader_card_seq" }
    end
  end
end
