# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'OmniAuth initializer' do
  around do |example|
    previous = OmniAuth.config.full_host
    example.run
  ensure
    OmniAuth.config.full_host = previous
  end

  def load_initializer(full_host)
    allow(ENV).to receive(:fetch).and_call_original
    allow(ENV).to receive(:fetch).with('OMNIAUTH_FULL_HOST', nil).and_return(full_host)
    load Rails.root.join('config/initializers/omniauth.rb')
  end

  it 'builds the callback URLs from OMNIAUTH_FULL_HOST, not from the Host header' do
    load_initializer('https://gifters.fr')

    expect(OmniAuth.config.full_host).to eq('https://gifters.fr')
  end

  it 'keeps the request host when the variable is not set (development, test)' do
    OmniAuth.config.full_host = nil
    load_initializer(nil)

    expect(OmniAuth.config.full_host).to be_nil
  end
end
