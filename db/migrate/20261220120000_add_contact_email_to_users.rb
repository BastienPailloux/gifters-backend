# frozen_string_literal: true

class AddContactEmailToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :contact_email, :string
  end
end
