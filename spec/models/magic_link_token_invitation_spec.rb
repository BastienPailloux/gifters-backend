# frozen_string_literal: true

require 'rails_helper'

# Lien magique depuis une invitation (GIF-13) : il porte l'invitation, et crée le compte
# d'une adresse inconnue (l'adresse est prouvée par le lien reçu).
RSpec.describe MagicLinkToken, type: :model do
  let(:admin) { create(:user) }
  let(:group) { create(:group).tap { |g| g.add_user(admin, 'admin') } }
  let(:invitation) { create(:invitation, group: group, created_by: admin) }

  describe '.issue_for with an invitation' do
    it 'keeps the invitation with the token' do
      user = create(:user)
      raw = described_class.issue_for(user, invitation: invitation)

      expect(described_class.find_usable(raw).invitation).to eq(invitation)
    end
  end

  describe '.issue_for_sign_up' do
    it 'issues a token for an address without account, tied to the invitation' do
      raw = described_class.issue_for_sign_up('Paul@Example.com ', invitation: invitation)

      token = described_class.find_usable(raw)
      expect(token).to be_sign_up
      expect(token.email).to eq('paul@example.com')
      expect(token.user).to be_nil
      expect(token.invitation).to eq(invitation)
    end
  end

  describe '.consume of a sign up token' do
    let(:raw) { described_class.issue_for_sign_up('paul@example.com', invitation: invitation) }

    it 'creates a confirmed standard account without password, once' do
      user = described_class.consume(raw, name: ' Paul ', locale: 'en')

      expect(user).to be_persisted
      expect(user).to have_attributes(email: 'paul@example.com', name: 'Paul', account_type: 'standard',
                                      locale: 'en', password?: false)
      expect(user).to be_confirmed
      expect(described_class.consume(raw, name: 'Paul')).to be_nil
    end

    it 'needs a name, and keeps the token for another try' do
      expect(described_class.consume(raw, name: ' ')).to be_nil
      expect(described_class.find_usable(raw)).to be_present
      expect(User.where(email: 'paul@example.com')).to be_empty
    end

    it 'signs in the account created meanwhile with this address (e.g. through Google)' do
      raw # issued before the account exists
      existing = create(:user, email: 'paul@example.com')

      expect(described_class.find_usable(raw).account).to eq(existing)
      expect(described_class.consume(raw)).to eq(existing)
    end

    it 'signs in the account created by someone else at the same moment instead of failing' do
      raw
      existing = create(:user, email: 'paul@example.com')
      # As if the account appeared between the lookup and the creation.
      allow_any_instance_of(described_class).to receive(:account).and_return(nil)

      expect(described_class.consume(raw, name: 'Paul')).to eq(existing)
      expect(User.where(email: 'paul@example.com').count).to eq(1)
    end

    it 'refuses when the address now belongs to a managed profile' do
      raw
      parent = create(:user)
      create(:managed_user, parent: parent, email: 'paul@example.com')

      expect(described_class.find_usable(raw)).to be_nil
      expect(described_class.consume(raw, name: 'Paul')).to be_nil
    end
  end

  it 'loses its invitation, not its validity, when the invitation is deleted' do
    raw = described_class.issue_for(create(:user), invitation: invitation)

    invitation.destroy

    expect(described_class.find_usable(raw).invitation).to be_nil
  end
end
