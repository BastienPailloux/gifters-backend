# frozen_string_literal: true

# Cadeau à plusieurs (GIF-10) : objectif du pot et engagements de chacun (pas de paiement).
class CreateContributions < ActiveRecord::Migration[8.1]
  def change
    add_column :gift_ideas, :goal_amount, :decimal, precision: 10, scale: 2

    create_table :contributions do |t|
      # Index composite unique ci-dessous : il sert aussi aux recherches par gift_idea_id
      t.references :gift_idea, null: false, index: false, foreign_key: { on_delete: :cascade }
      t.references :user, null: false, foreign_key: { on_delete: :cascade }
      t.decimal :amount, precision: 10, scale: 2, null: false
      t.timestamps
    end
    add_index :contributions, %i[gift_idea_id user_id], unique: true
    add_check_constraint :contributions, 'amount > 0', name: 'contributions_amount_positive'
  end
end
