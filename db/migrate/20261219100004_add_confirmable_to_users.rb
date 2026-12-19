# frozen_string_literal: true

# Devise :confirmable. Existing accounts stay unconfirmed on purpose: their
# address was never verified, so Google / Apple are not linked to them
# automatically until they confirm it (link, magic link or password reset).
class AddConfirmableToUsers < ActiveRecord::Migration[8.1]
  def change
    change_table :users, bulk: true do |t|
      t.string :confirmation_token
      t.datetime :confirmed_at
      t.datetime :confirmation_sent_at
    end
    add_index :users, :confirmation_token, unique: true
  end
end
