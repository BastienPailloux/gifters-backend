# frozen_string_literal: true

# proposed/buying/bought -> available/reserved/shared/bought.
# SQL brut : on ne dépend pas du modèle. `shared` n'existe pas avant :
# il redescend en buying (avec acheteur) ou proposed.
class RenameGiftIdeaStatuses < ActiveRecord::Migration[8.1]
  def up
    execute "UPDATE gift_ideas SET status = 'available' WHERE status = 'proposed' OR status IS NULL"
    execute "UPDATE gift_ideas SET status = 'reserved' WHERE status = 'buying'"
    change_table :gift_ideas, bulk: true do |t|
      t.change_default :status, from: nil, to: 'available'
      t.change_null :status, false
    end
  end

  def down
    change_table :gift_ideas, bulk: true do |t|
      t.change_null :status, true
      t.change_default :status, from: 'available', to: nil
    end
    execute "UPDATE gift_ideas SET status = 'proposed' WHERE status = 'available'"
    execute "UPDATE gift_ideas SET status = 'buying' WHERE status IN ('reserved', 'shared') AND buyer_id IS NOT NULL"
    execute "UPDATE gift_ideas SET status = 'proposed' WHERE status IN ('reserved', 'shared')"
  end
end
