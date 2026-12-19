# frozen_string_literal: true

class AddWishFieldsToGiftIdeas < ActiveRecord::Migration[8.1]
  def change
    change_table :gift_ideas, bulk: true do |t|
      t.string :desire_level
      t.boolean :group_gift_allowed, default: false, null: false
      t.text :note
      t.string :merchant
      t.boolean :price_is_approximate, default: false, null: false
      t.string :kind, default: 'object', null: false
    end
  end
end
