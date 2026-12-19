# frozen_string_literal: true

require 'rails_helper'

RSpec.describe LocalePreference do
  describe '.resolve' do
    it 'prefers the locale of the user' do
      expect(described_class.resolve(user: 'en', cookie: 'fr', accept_language: 'fr-FR')).to eq(:en)
    end

    it 'falls back to the cookie when the user has no locale' do
      expect(described_class.resolve(user: nil, cookie: 'en', accept_language: 'fr-FR')).to eq(:en)
    end

    it 'falls back to the Accept-Language header without user locale nor cookie' do
      expect(described_class.resolve(user: '', cookie: nil, accept_language: 'en-GB,en;q=0.9')).to eq(:en)
    end

    it 'defaults to French' do
      expect(described_class.resolve(user: nil, cookie: nil, accept_language: nil)).to eq(:fr)
    end

    it 'skips values that are not an available locale' do
      expect(described_class.resolve(user: 'de', cookie: 'xx', accept_language: 'es')).to eq(:fr)
    end
  end

  describe '.from_accept_language' do
    it 'reads the language of a regional tag' do
      expect(described_class.from_accept_language('en-US')).to eq(:en)
    end

    it 'takes the available language with the highest quality' do
      expect(described_class.from_accept_language('de-DE,de;q=0.9,en;q=0.7,fr;q=0.8')).to eq(:fr)
    end

    it 'keeps the header order between equal qualities' do
      expect(described_class.from_accept_language('en, fr')).to eq(:en)
    end

    it 'ignores languages refused with q=0' do
      expect(described_class.from_accept_language('en;q=0, fr;q=0.1')).to eq(:fr)
    end

    it 'is case insensitive' do
      expect(described_class.from_accept_language('EN-us')).to eq(:en)
    end

    it 'returns nil when no language is available' do
      expect(described_class.from_accept_language('de, *')).to be_nil
    end

    it 'returns nil for a blank or malformed header' do
      expect(described_class.from_accept_language(nil)).to be_nil
      expect(described_class.from_accept_language(';;q=,')).to be_nil
    end
  end

  describe '.available' do
    it 'returns the locale as a symbol when it is available' do
      expect(described_class.available('en')).to eq(:en)
    end

    it 'returns nil otherwise' do
      expect(described_class.available('de')).to be_nil
      expect(described_class.available(nil)).to be_nil
    end
  end
end
