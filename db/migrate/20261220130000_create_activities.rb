# frozen_string_literal: true

# Journal « Dans tes cercles » (GIF-15) : qui a fait quoi, sur quoi, dans quel cercle.
class CreateActivities < ActiveRecord::Migration[8.1]
  def change
    create_table :activities do |t|
      t.references :actor, null: false, foreign_key: { to_table: :users, on_delete: :cascade }
      t.string :verb, null: false
      t.references :subject, polymorphic: true, null: false
      t.references :group, foreign_key: { on_delete: :cascade }

      t.timestamps
    end
    add_index :activities, :created_at
  end
end
