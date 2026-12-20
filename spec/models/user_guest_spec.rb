# frozen_string_literal: true

require 'rails_helper'

RSpec.describe User, 'guest account' do
  it 'is valid with a name only' do
    expect(build(:guest_user, name: 'Paul')).to be_valid
  end

  it 'requires a name' do
    expect(build(:guest_user, name: '')).not_to be_valid
  end

  it 'accepts a contact e-mail already used by an account' do
    create(:user, email: 'a@b.fr')
    expect(build(:guest_user, contact_email: 'a@b.fr')).to be_valid
  end

  it 'limits the name of a guest, typed on a public page' do
    expect(build(:guest_user, name: 'a' * 50)).to be_valid
    expect(build(:guest_user, name: 'a' * 51)).not_to be_valid
  end

  it 'limits the contact e-mail of a guest' do
    expect(build(:guest_user, contact_email: "#{'a' * 250}@b.fr")).not_to be_valid
  end

  it 'rejects a malformed contact e-mail' do
    expect(build(:guest_user, contact_email: 'pas-un-mail')).not_to be_valid
  end

  it 'cannot have a parent' do
    expect(build(:guest_user, parent: create(:user))).not_to be_valid
  end

  it 'can never sign in' do
    expect(create(:guest_user).active_for_authentication?).to be(false)
  end

  it 'is excluded from User.standard and User.managed' do
    guest = create(:guest_user)
    expect(User.guest).to include(guest)
    expect(User.standard).not_to include(guest)
    expect(User.managed).not_to include(guest)
  end
end
