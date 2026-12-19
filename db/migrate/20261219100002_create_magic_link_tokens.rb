# frozen_string_literal: true

# Single use sign in links sent by e-mail. Only the SHA-256 digest of the
# token is stored: a leaked database does not leak usable links.
class CreateMagicLinkTokens < ActiveRecord::Migration[8.1]
  def change
    create_table :magic_link_tokens do |t|
      t.references :user, null: false, foreign_key: { on_delete: :cascade }
      t.string :token_digest, null: false
      t.datetime :expires_at, null: false
      t.datetime :used_at
      t.timestamps
    end

    add_index :magic_link_tokens, :token_digest, unique: true
  end
end
