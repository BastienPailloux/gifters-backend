# frozen_string_literal: true

require 'rails_helper'

RSpec.describe User, 'e-mail confirmation (Devise :confirmable)', type: :model do
  def sign_up(email = 'alix@example.com')
    described_class.create!(name: 'Alix', email: email, password: 'secret123')
  end

  it 'starts unconfirmed but can still sign in' do
    user = sign_up

    expect(user).not_to be_confirmed
    expect(user).to be_active_for_authentication
  end

  it 'e-mails the confirmation link on sign up when NEW_UI is enabled' do
    allow(NewUi).to receive(:enabled?).and_return(true)

    sign_up

    mail = ActionMailer::Base.deliveries.last
    expect(mail.to).to eq(['alix@example.com'])
    expect(mail.html_part.body.decoded).to match(%r{/confirmation\?confirmation_token=[\w-]+})
  end

  it 'sends nothing while NEW_UI is disabled (no page to confirm on)' do
    allow(NewUi).to receive(:enabled?).and_return(false)

    sign_up

    expect(ActionMailer::Base.deliveries).to be_empty
  end

  it 'never asks a managed profile to confirm' do
    allow(NewUi).to receive(:enabled?).and_return(true)

    create(:managed_user, email: 'lea@example.com')

    expect(ActionMailer::Base.deliveries).to be_empty
  end

  it 'becomes unconfirmed again when the e-mail changes (and confirms the new one directly)' do
    user = create(:user)

    user.update!(email: 'new-address@example.com')

    expect(user.reload).not_to be_confirmed
    expect(user.email).to eq('new-address@example.com')
  end

  it 'stays confirmed when other attributes change' do
    user = create(:user)

    user.update!(name: 'Other')

    expect(user.reload).to be_confirmed
  end

  it 'is confirmed by a password reset (the reset link proves the address)' do
    user = create(:user, :unconfirmed)
    token = user.send_reset_password_instructions

    described_class.reset_password_by_token(reset_password_token: token, password: 'new-secret',
                                            password_confirmation: 'new-secret')

    expect(user.reload).to be_confirmed
  end

  it 'unlinks the providers of an unconfirmed account taken back by a password reset' do
    user = create(:user, :unconfirmed)
    create(:identity, user: user, uid: 'attacker-google')
    token = user.send_reset_password_instructions

    described_class.reset_password_by_token(reset_password_token: token, password: 'new-secret',
                                            password_confirmation: 'new-secret')

    expect(user.identities.reload).to be_empty
  end

  it 'keeps the providers when the reset fails' do
    user = create(:user, :unconfirmed)
    create(:identity, user: user)
    token = user.send_reset_password_instructions

    described_class.reset_password_by_token(reset_password_token: token, password: 'new-secret',
                                            password_confirmation: 'other')

    expect(user.reload).not_to be_confirmed
    expect(user.identities.count).to eq(1)
  end

  it 'keeps the providers of a confirmed account on password reset' do
    user = create(:user)
    create(:identity, user: user)
    token = user.send_reset_password_instructions

    described_class.reset_password_by_token(reset_password_token: token, password: 'new-secret',
                                            password_confirmation: 'new-secret')

    expect(user.identities.reload.count).to eq(1)
  end

  describe 'providers linked before the address was confirmed (pre-hijacking)' do
    it 'unlinks them when the account is confirmed with the e-mailed link' do
      attacker = create(:user, email: 'attacker@example.com')
      create(:identity, user: attacker, uid: 'attacker-google')
      attacker.update!(email: 'victim@example.com')
      attacker.send_confirmation_instructions
      token = ActionMailer::Base.deliveries.last.text_part.body.decoded[/confirmation_token=([\w-]+)/, 1]

      described_class.confirm_by_token(token)

      expect(attacker.reload).to be_confirmed
      expect(attacker.identities).to be_empty
    end

    it 'keeps the identity of an account created through a provider (confirmed at creation)' do
      user = described_class.new_without_password(name: 'Alix', email: 'alix@example.com')
      user.identities.build(provider: 'apple', uid: 'a-1')
      user.skip_confirmation!
      user.save!

      expect(user.reload.identities.count).to eq(1)
    end
  end

  describe 'e-mail change (pre-hijacking through a stale link)' do
    let(:user) { create(:user, :unconfirmed, email: 'attacker@example.com') }

    it 'invalidates a confirmation link issued for the previous address' do
      user.send_confirmation_instructions
      token = ActionMailer::Base.deliveries.last.text_part.body.decoded[/confirmation_token=([\w-]+)/, 1]

      user.update!(email: 'victim@example.com')
      described_class.confirm_by_token(token)

      expect(user.reload).not_to be_confirmed
    end

    it 'invalidates the magic links issued for the previous address' do
      raw = MagicLinkToken.issue_for(user)

      user.update!(email: 'victim@example.com')

      expect(MagicLinkToken.consume(raw)).to be_nil
      expect(user.reload).not_to be_confirmed
    end
  end
end
