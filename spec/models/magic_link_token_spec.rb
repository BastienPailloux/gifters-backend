# frozen_string_literal: true

require 'rails_helper'

RSpec.describe MagicLinkToken, type: :model do
  let(:user) { create(:user) }

  describe '.issue_for' do
    it 'returns a raw token and stores only its digest, valid 15 minutes' do
      freeze_time do
        raw = described_class.issue_for(user)

        record = described_class.last
        expect(raw).to be_a(String).and(satisfy { |t| t.length >= 40 })
        expect(record.token_digest).to eq(described_class.digest(raw))
        expect(record.token_digest).not_to eq(raw)
        expect(record.expires_at).to eq(15.minutes.from_now)
        expect(record.user).to eq(user)
      end
    end
  end

  describe '.consume' do
    it 'returns the user once, then nil (single use)' do
      raw = described_class.issue_for(user)

      expect(described_class.consume(raw)).to eq(user)
      expect(described_class.consume(raw)).to be_nil
    end

    it 'refuses an expired token' do
      raw = described_class.issue_for(user)

      travel 16.minutes do
        expect(described_class.consume(raw)).to be_nil
      end
    end

    it 'refuses an unknown or blank token' do
      expect(described_class.consume('nope')).to be_nil
      expect(described_class.consume(nil)).to be_nil
    end

    it 'refuses a token whose user can no longer sign in' do
      raw = described_class.issue_for(user)
      user.update_columns(account_type: 'managed') # rubocop:disable Rails/SkipsModelValidations

      expect(described_class.consume(raw)).to be_nil
    end
  end

  describe 'confirmation of the address (pre-hijacking)' do
    it 'confirms an unconfirmed account and discards the password set before (maybe by someone else)' do
      squatted = create(:user, :unconfirmed, password: 'attacker-pass')
      raw = described_class.issue_for(squatted)

      user = described_class.consume(raw)

      expect(user).to be_confirmed.and(have_attributes(password_discarded?: true))
      expect(user.reload.valid_password?('attacker-pass')).to be(false)
      expect(user.password?).to be(false)
    end

    it 'unlinks the providers attached to the unconfirmed account (maybe by its squatter)' do
      squatted = create(:user, :unconfirmed, password: 'attacker-pass')
      create(:identity, user: squatted, provider: 'google_oauth2', uid: 'attacker-google')
      raw = described_class.issue_for(squatted)

      described_class.consume(raw)

      expect(squatted.identities.reload).to be_empty
    end

    it 'keeps the providers of an account already confirmed' do
      create(:identity, user: user)
      raw = described_class.issue_for(user)

      described_class.consume(raw)

      expect(user.identities.reload.count).to eq(1)
    end

    it 'keeps the password of an account already confirmed' do
      raw = described_class.issue_for(user)

      expect(described_class.consume(raw).password_discarded?).to be(false)
      expect(user.reload.valid_password?('password')).to be(true)
    end

    it 'keeps an unconfirmed account without password as is' do
      passwordless = User.new_without_password(name: 'Alix', email: 'alix@example.com')
      passwordless.save!
      raw = described_class.issue_for(passwordless)

      expect(described_class.consume(raw)).to be_confirmed.and(have_attributes(password_discarded?: false))
    end
  end

  describe '.find_usable' do
    it 'finds a pending token without consuming it' do
      raw = described_class.issue_for(user)

      expect(described_class.find_usable(raw)&.user).to eq(user)
      expect(described_class.consume(raw)).to eq(user)
      expect(described_class.find_usable(raw)).to be_nil
    end
  end

  it 'is destroyed with its user' do
    described_class.issue_for(user)

    expect { user.destroy }.to change(described_class, :count).by(-1)
  end
end
