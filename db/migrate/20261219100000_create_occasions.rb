class CreateOccasions < ActiveRecord::Migration[8.1]
  def change
    create_table :occasions do |t|
      t.references :group, null: false, foreign_key: true
      t.string :kind, null: false
      t.string :title
      t.date :date, null: false
      t.references :celebrated_user, foreign_key: { to_table: :users }
      t.decimal :budget, precision: 10, scale: 2
      t.boolean :auto_generated, null: false, default: false
      t.timestamps
    end

    add_index :occasions, :date
    add_index :occasions, %i[group_id celebrated_user_id date],
              unique: true, where: "auto_generated", name: 'index_occasions_auto_birthdays_unique'

    create_table :occasion_participants do |t|
      t.references :occasion, null: false, foreign_key: true
      t.references :user, null: false, foreign_key: true
      t.timestamps
    end
    add_index :occasion_participants, %i[occasion_id user_id], unique: true

    add_reference :gift_ideas, :occasion, foreign_key: true
  end
end
