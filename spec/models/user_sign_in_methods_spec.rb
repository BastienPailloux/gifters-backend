# frozen_string_literal: true

require 'rails_helper'

RSpec.describe User, 'sign in methods', type: :model do
  it { is_expected.to have_many(:identities).dependent(:destroy) }

  describe '#password?' do
    it 'is true for an account created with a password' do
      expect(create(:user).password?).to be(true)
    end

    it 'is false for an account created without password (Google, Apple)' do
      user = described_class.new_without_password(name: 'Alix', email: 'alix@example.com')
      user.save!

      expect(user.reload.password?).to be(false)
      expect(user.encrypted_password).to be_present
    end

    it 'becomes true once a password is chosen (profile or reset)' do
      user = described_class.new_without_password(name: 'Alix', email: 'alix@example.com')
      user.save!

      user.update!(password: 'chosen-pass', password_confirmation: 'chosen-pass')

      expect(user.reload.password?).to be(true)
    end

    it 'stays false when other attributes change' do
      user = described_class.new_without_password(name: 'Alix', email: 'alix@example.com')
      user.save!

      user.update!(name: 'Alix D.')

      expect(user.reload.password?).to be(false)
    end
  end

  describe '#can_unlink?' do
    let(:user) { create(:user) }

    it 'allows unlinking a provider when a password remains' do
      identity = create(:identity, user: user)

      expect(user.can_unlink?(identity)).to be(true)
    end

    it 'allows unlinking a provider when another provider remains' do
      user.update!(password_set: false)
      google = create(:identity, user: user, provider: 'google_oauth2')
      create(:identity, user: user, provider: 'apple')

      expect(user.can_unlink?(google)).to be(true)
    end

    it 'refuses to unlink the last sign in method' do
      user.update!(password_set: false)
      google = create(:identity, user: user)

      expect(user.can_unlink?(google)).to be(false)
    end
  end
end
