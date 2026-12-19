# frozen_string_literal: true

# Tirage au sort par occasion (GIF-12) : activation, exclusions (paires qui ne peuvent pas se
# tirer) et résultat (qui offre à qui).
class CreateSecretSanta < ActiveRecord::Migration[8.1]
  def change
    change_table :occasions, bulk: true do |t|
      t.boolean :secret_santa, null: false, default: false
      t.datetime :drawn_at
    end

    # Paire non orientée, rangée (user_id < excluded_user_id) : une seule ligne par paire.
    create_table :secret_santa_exclusions do |t|
      t.references :occasion, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.references :user, null: false, foreign_key: { on_delete: :cascade }
      t.references :excluded_user, null: false, foreign_key: { to_table: :users, on_delete: :cascade }
      t.timestamps
    end
    add_index :secret_santa_exclusions, %i[occasion_id user_id excluded_user_id], unique: true,
                                                                                    name: 'index_secret_santa_exclusions_unique'
    add_check_constraint :secret_santa_exclusions, 'user_id < excluded_user_id', name: 'secret_santa_exclusions_ordered'

    create_table :secret_santa_assignments do |t|
      t.references :occasion, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.references :giver, null: false, foreign_key: { to_table: :users, on_delete: :cascade }
      t.references :receiver, null: false, foreign_key: { to_table: :users, on_delete: :cascade }
      t.timestamps
    end
    add_index :secret_santa_assignments, %i[occasion_id giver_id], unique: true
    add_index :secret_santa_assignments, %i[occasion_id receiver_id], unique: true
    add_check_constraint :secret_santa_assignments, 'giver_id <> receiver_id', name: 'secret_santa_no_self_draw'
  end
end
