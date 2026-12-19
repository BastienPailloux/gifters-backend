# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Users::OmniauthAuthenticator do
  def auth(provider: 'google_oauth2', uid: 'uid-1', email: 'camille@example.com', email_verified: true, name: 'Camille')
    OmniAuth::AuthHash.new(provider: provider, uid: uid,
                           info: { email: email, email_verified: email_verified, name: name })
  end

  def call(auth_hash, current_user: nil)
    described_class.new.call(auth: auth_hash, current_user: current_user, locale: 'fr')
  end

  it 'treats the string "true" sent by some providers as a verified e-mail' do
    user = create(:user, email: 'camille@example.com')

    result = call(auth(email_verified: 'true'))

    expect(result.success).to eq(user: user, outcome: :linked)
  end

  it 'reports :signed_in, :linked and :created outcomes' do
    expect(call(auth).success[:outcome]).to eq(:created)
    expect(call(auth).success[:outcome]).to eq(:signed_in)
    other = create(:user, email: 'alix@example.com')
    expect(call(auth(provider: 'apple', uid: 'x', email: 'alix@example.com')).success)
      .to eq(user: other, outcome: :linked)
  end

  it 'fails with :email_taken for an account whose own address was never confirmed (pre-hijack)' do
    squatter = create(:user, :unconfirmed, email: 'camille@example.com')

    expect(call(auth).failure).to eq(:email_taken)
    expect(squatter.identities).to be_empty
  end

  it 'confirms the account it creates (the provider verified the address)' do
    user = call(auth).success[:user]

    expect(user).to be_confirmed
  end

  it 'fails with :email_taken for an unverified e-mail of an existing account' do
    create(:user, email: 'camille@example.com')

    expect(call(auth(email_verified: false)).failure).to eq(:email_taken)
  end

  it 'fails with :email_unverified instead of creating an account with an unverified e-mail' do
    expect { expect(call(auth(email_verified: false)).failure).to eq(:email_unverified) }
      .not_to change(User, :count)
  end

  it 'fails with :email_missing without e-mail' do
    expect(call(auth(email: nil)).failure).to eq(:email_missing)
  end

  it 'fails with :linked_elsewhere when linking an identity of another user' do
    create(:identity, uid: 'uid-1')

    expect(call(auth, current_user: create(:user)).failure).to eq(:linked_elsewhere)
  end

  it 'fails with :provider_already_linked when the user already has this provider' do
    user = create(:user)
    create(:identity, user: user, uid: 'other')

    expect(call(auth, current_user: user).failure).to eq(:provider_already_linked)
  end

  it 'fails with :unconfirmed when the signed in account has not confirmed its address' do
    squatter = create(:user, :unconfirmed)

    expect(call(auth, current_user: squatter).failure).to eq(:unconfirmed)
    expect(squatter.identities).to be_empty
  end

  it 'returns :already_linked when the identity is already the current user one' do
    user = create(:user)
    create(:identity, user: user, uid: 'uid-1')

    expect(call(auth, current_user: user).success).to eq(user: user, outcome: :already_linked)
  end

  it 'does not sign in a managed account through its identity' do
    managed = create(:managed_user)
    create(:identity, user: managed, uid: 'uid-1')

    expect(call(auth).failure).to eq(:inactive)
  end
end
