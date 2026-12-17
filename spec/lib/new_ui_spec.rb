# frozen_string_literal: true

require 'rails_helper'

RSpec.describe NewUi do
  describe '.enabled?' do
    around do |example|
      original = ENV.fetch('NEW_UI', nil)
      example.run
    ensure
      ENV['NEW_UI'] = original
    end

    it 'is disabled when NEW_UI is unset' do
      ENV.delete('NEW_UI')
      expect(described_class.enabled?).to be(false)
    end

    %w[1 true TRUE yes on].each do |value|
      it "is enabled when NEW_UI=#{value}" do
        ENV['NEW_UI'] = value
        expect(described_class.enabled?).to be(true)
      end
    end

    %w[0 false no off].push('').each do |value|
      it "is disabled when NEW_UI=#{value.inspect}" do
        ENV['NEW_UI'] = value
        expect(described_class.enabled?).to be(false)
      end
    end
  end

  describe '.matches?' do
    it 'delegates to .enabled? so it can be used as a route constraint' do
      allow(described_class).to receive(:enabled?).and_return(true)
      expect(described_class.matches?(instance_double(ActionDispatch::Request))).to be(true)
    end
  end
end
