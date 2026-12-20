# frozen_string_literal: true

# Revocable share link of a wish list, opened without an account (GIF-14).
class CreateListShareLinks < ActiveRecord::Migration[8.1]
  def change
    create_table :list_share_links do |t|
      t.references :owner, null: false, foreign_key: { to_table: :users }
      t.references :created_by, null: false, foreign_key: { to_table: :users }
      t.string :token, null: false
      t.datetime :revoked_at

      t.timestamps
    end
    add_index :list_share_links, :token, unique: true
  end
end
