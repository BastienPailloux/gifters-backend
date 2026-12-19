# frozen_string_literal: true

require 'rails_helper'

RSpec.describe GiftIdea::LegacyStatus do
  describe '.to_legacy' do
    it 'maps new statuses to the legacy API values' do
      expect(described_class.to_legacy('available')).to eq('proposed')
      expect(described_class.to_legacy('reserved')).to eq('buying')
      expect(described_class.to_legacy('shared')).to eq('buying')
      expect(described_class.to_legacy('bought')).to eq('bought')
    end
  end

  describe '.from_param' do
    it 'accepts legacy names' do
      expect(described_class.from_param('proposed')).to eq(['available'])
      expect(described_class.from_param('buying')).to eq(%w[reserved shared])
      expect(described_class.from_param('bought')).to eq(['bought'])
    end

    it 'accepts new names' do
      expect(described_class.from_param('reserved')).to eq(['reserved'])
      expect(described_class.from_param('available')).to eq(['available'])
    end

    it 'returns an empty array for unknown values' do
      expect(described_class.from_param('nope')).to eq([])
    end
  end
end
