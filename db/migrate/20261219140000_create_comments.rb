# frozen_string_literal: true

# Discussion sur un cadeau (GIF-11) : messages à plat, sans fil ni édition.
class CreateComments < ActiveRecord::Migration[8.1]
  def change
    create_table :comments do |t|
      # Index composite ci-dessous : il sert aussi aux recherches par gift_idea_id
      t.references :gift_idea, null: false, index: false, foreign_key: { on_delete: :cascade }
      t.references :user, null: false, foreign_key: { on_delete: :cascade }
      t.text :body, null: false
      t.timestamps
    end
    add_index :comments, %i[gift_idea_id created_at id]
  end
end
