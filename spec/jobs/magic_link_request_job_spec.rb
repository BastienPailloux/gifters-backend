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

  # Depuis la page Bienvenue d'une invitation (GIF-13)
  context 'with an invitation code' do
    let(:admin) { create(:user, name: 'Claire') }
    let(:group) { create(:group, name: 'Famille Pailloux').tap { |g| g.add_user(admin, 'admin') } }
    let!(:invitation) { create(:invitation, group: group, created_by: admin) }

    it 'e-mails a sign in link carrying the invitation to an existing account' do
      user = create(:user, email: 'camille@example.com')

      described_class.perform_now('camille@example.com', invitation.code)

      expect(user.magic_link_tokens.sole.invitation).to eq(invitation)
      expect(ActionMailer::Base.deliveries.sole.to).to eq(['camille@example.com'])
    end

    it 'e-mails a sign up link to an unknown address' do
      described_class.perform_now(' Paul@Example.com', invitation.code)

      token = MagicLinkToken.sole
      expect(token).to be_sign_up
      expect(token).to have_attributes(email: 'paul@example.com', invitation: invitation)
      mail = ActionMailer::Base.deliveries.sole
      expect(mail.to).to eq(['paul@example.com'])
      expect(mail.subject).to include('Famille Pailloux')
    end

    it 'sends nothing to an unknown address when the invitation is no longer active' do
      invitation.revoke!

      described_class.perform_now('paul@example.com', invitation.code)
      described_class.perform_now('paul@example.com', 'zzzz-zz')

      expect(ActionMailer::Base.deliveries).to be_empty
      expect(MagicLinkToken.count).to eq(0)
    end

    it 'ignores the code of an admin invitation' do
      admin_invitation = create(:invitation, :admin, group: group, created_by: admin)

      described_class.perform_now('paul@example.com', admin_invitation.code)

      expect(MagicLinkToken.count).to eq(0)
    end

    it 'sends nothing to a managed profile' do
      create(:managed_user, email: 'lea@example.com')

      described_class.perform_now('lea@example.com', invitation.code)

      expect(ActionMailer::Base.deliveries).to be_empty
    end

    it 'ignores what is not an e-mail address' do
      described_class.perform_now('not an address', invitation.code)

      expect(MagicLinkToken.count).to eq(0)
    end
  end
end
