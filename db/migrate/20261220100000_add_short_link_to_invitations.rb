# frozen_string_literal: true

# Invitations v2 (GIF-13): short link gifters.fr/i/<code>, valid 7 days, revocable.
# Existing invitations get a code and 7 days from now, so links already sent keep
# working for a week.
class AddShortLinkToInvitations < ActiveRecord::Migration[8.1]
  ALPHABET = 'abcdefghjkmnpqrstuvwxyz23456789'

  class MigrationInvitation < ActiveRecord::Base
    self.table_name = 'invitations'
  end

  def up
    change_table :invitations, bulk: true do |t|
      t.string :code
      t.datetime :expires_at
      t.datetime :revoked_at
      t.datetime :renewal_requested_at
    end

    backfill

    change_column_null :invitations, :code, false # rubocop:disable Rails/BulkChangeTable
    change_column_null :invitations, :expires_at, false
    add_index :invitations, :code, unique: true
  end

  def down
    remove_index :invitations, :code
    change_table :invitations, bulk: true do |t|
      t.remove :code, :expires_at, :revoked_at, :renewal_requested_at
    end
  end

  private

  def backfill
    expires_at = 7.days.from_now
    taken = Set.new
    MigrationInvitation.find_each do |invitation|
      code = nil
      loop do
        code = random_code
        break if taken.add?(code)
      end
      invitation.update_columns(code: code, expires_at: expires_at) # rubocop:disable Rails/SkipsModelValidations
    end
  end

  def random_code
    chars = Array.new(6) { ALPHABET[SecureRandom.random_number(ALPHABET.size)] }.join
    "#{chars[0, 4]}-#{chars[4, 2]}"
  end
end
