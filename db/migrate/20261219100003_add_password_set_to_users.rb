# frozen_string_literal: true

# False for the accounts created through Google or Apple until their owner
# chooses a password (they get a random one nobody knows).
class AddPasswordSetToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :password_set, :boolean, default: true, null: false
  end
end
