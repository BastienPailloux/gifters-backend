# frozen_string_literal: true

# Journal des notifications envoyées (GIF-16) : la clé, unique par personne, empêche un job qui
# repasse d'envoyer deux fois le même rappel.
class CreateNotifications < ActiveRecord::Migration[8.1]
  def change
    create_table :notifications do |t|
      t.references :user, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.string :kind, null: false
      t.string :key, null: false
      t.references :subject, polymorphic: true
      t.jsonb :data, null: false, default: {}
      t.timestamps
    end
    add_index :notifications, %i[user_id key], unique: true
    add_index :notifications, %i[user_id kind created_at]
  end
end
