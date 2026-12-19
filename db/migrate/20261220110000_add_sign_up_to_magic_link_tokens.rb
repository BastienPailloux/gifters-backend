# frozen_string_literal: true

# Magic link sent from an invitation (GIF-13): it carries the invitation, and may be
# for an address without account yet (user_id null, email set), created when used.
class AddSignUpToMagicLinkTokens < ActiveRecord::Migration[8.1]
  def change
    change_table :magic_link_tokens, bulk: true do |t|
      t.change_null :user_id, true
      t.string :email
      t.references :invitation, foreign_key: { on_delete: :nullify }
      t.check_constraint 'user_id IS NOT NULL OR email IS NOT NULL', name: 'magic_link_tokens_user_or_email'
    end
  end
end
