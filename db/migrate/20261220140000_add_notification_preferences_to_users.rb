# frozen_string_literal: true

# Rappels et notifications par e-mail (GIF-16) : un interrupteur par type, tous activés par défaut.
class AddNotificationPreferencesToUsers < ActiveRecord::Migration[8.1]
  def change
    change_table :users, bulk: true do |t|
      t.boolean :notify_occasion_reminders, null: false, default: true
      t.boolean :notify_new_wishes, null: false, default: true
      t.boolean :notify_discussions, null: false, default: true
    end
  end
end
