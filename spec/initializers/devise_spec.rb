# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Devise configuration' do
  # Devise 5 defaults secret_key to Rails.application.secret_key_base
  # (ENV["SECRET_KEY_BASE"] in production when set). Devise 4 used
  # credentials.secret_key_base first: keep that so tokens issued before the
  # upgrade (password reset, confirmation) stay valid.
  around do |example|
    original = Devise.secret_key
    example.run
  ensure
    Devise.secret_key = original
  end

  it 'uses the credentials secret_key_base even when app secret_key_base differs' do
    allow(Rails.application).to receive(:secret_key_base).and_return('env-secret-key-base')
    Devise.secret_key = nil

    load Rails.root.join('config/initializers/devise.rb')
    # Same fallback as Devise 5's "devise.secret_key" railtie initializer
    Devise.secret_key ||= Rails.application.secret_key_base

    expect(Devise.secret_key).to eq(Rails.application.credentials.secret_key_base)
  end

  # Remember cookie, stored location and sign out hooks resolve the scope with
  # find_scope!: it must be the web session scope, not the API JWT one.
  it 'resolves a user to the web session scope (:user) first' do
    expect(Devise::Mapping.find_scope!(build(:user))).to eq(:user)
  end
end
