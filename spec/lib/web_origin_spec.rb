# frozen_string_literal: true

require 'rails_helper'

RSpec.describe WebOrigin do
  around do |example|
    original = ENV.fetch('WEB_ORIGIN', nil)
    example.run
  ensure
    ENV['WEB_ORIGIN'] = original
  end

  it 'gives the origin of the web UI and the URL options built from it' do
    ENV['WEB_ORIGIN'] = 'https://gifters.fr/'

    expect(described_class.url).to eq('https://gifters.fr')
    expect(described_class.url_options).to eq(host: 'gifters.fr', protocol: 'https')
  end

  it 'keeps a non default port' do
    ENV['WEB_ORIGIN'] = 'http://localhost:3000'

    expect(described_class.url_options).to eq(host: 'localhost', protocol: 'http', port: 3000)
  end

  it 'is empty when unset: the default URL options apply (development, test)' do
    ENV.delete('WEB_ORIGIN')

    expect(described_class.url).to be_nil
    expect(described_class.url_options).to eq({})
  end
end
