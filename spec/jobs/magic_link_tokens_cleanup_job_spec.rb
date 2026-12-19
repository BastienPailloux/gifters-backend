# frozen_string_literal: true

require 'rails_helper'

RSpec.describe MagicLinkTokensCleanupJob, type: :job do
  it 'deletes the tokens expired for more than a day, used or not, and keeps the others' do
    user = create(:user)
    old = create(:magic_link_token, user: user, expires_at: 2.days.ago)
    old_used = create(:magic_link_token, user: user, expires_at: 2.days.ago, used_at: 2.days.ago)
    recent = create(:magic_link_token, user: user, expires_at: 1.hour.ago)
    pending = create(:magic_link_token, user: user)

    described_class.perform_now

    expect(MagicLinkToken.ids).to contain_exactly(recent.id, pending.id)
    expect(MagicLinkToken.where(id: [old.id, old_used.id])).to be_empty
  end

  it 'is scheduled every day in production' do
    recurring = YAML.load_file(Rails.root.join('config/recurring.yml'))

    expect(recurring.dig('production', 'magic_link_tokens_cleanup', 'class')).to eq('MagicLinkTokensCleanupJob')
  end
end
