# frozen_string_literal: true

require 'rails_helper'

RSpec.describe MagicLinkRequestJob, type: :job do
  it 'e-mails a link to an account that can sign in' do
    user = create(:user, email: 'camille@example.com')

    described_class.perform_now('camille@example.com')

    expect(ActionMailer::Base.deliveries.map(&:to)).to eq([['camille@example.com']])
    expect(user.magic_link_tokens.count).to eq(1)
  end

  it 'does nothing for an unknown address or a managed profile' do
    create(:managed_user, email: 'lea@example.com')

    described_class.perform_now('nobody@example.com')
    described_class.perform_now('lea@example.com')

    expect(ActionMailer::Base.deliveries).to be_empty
    expect(MagicLinkToken.count).to eq(0)
  end
end
