# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Ruban::Palette do
  describe '.contrast' do
    it 'is 21:1 between black and white' do
      expect(described_class.contrast('#000000', '#FFFFFF')).to be_within(0.01).of(21.0)
    end

    it 'is symmetric' do
      expect(described_class.contrast('#D23A22', '#FFFFFF'))
        .to eq(described_class.contrast('#FFFFFF', '#D23A22'))
    end

    it 'is 1:1 for the same color' do
      expect(described_class.contrast('#F3EDE4', '#F3EDE4')).to be_within(0.001).of(1.0)
    end
  end

  describe 'charte colors' do
    it 'has the six brand colors of the Ruban charte' do
      expect(described_class::COLORS).to include(
        ruban: '#D23A22', beurre: '#FFD45C', encre: '#1B1722',
        sapin: '#1E5A47', papier: '#FFFCF7', kraft: '#F3EDE4'
      )
    end

    it 'matches the Tailwind @theme tokens' do
      css = Rails.root.join('app/assets/tailwind/application.css').read
      theme_colors = css.scan(/--color-([a-z-]+):\s*(#[0-9A-Fa-f]{6});/).to_h do |name, hex|
        [name.tr('-', '_').to_sym, hex.upcase]
      end

      expect(theme_colors).to eq(described_class::COLORS)
    end
  end

  describe 'text pairs used by the components' do
    described_class::TEXT_PAIRS.each do |text, background|
      it "keeps #{text} on #{background} at 4.5:1 or more (WCAG AA)" do
        ratio = described_class.contrast(described_class::COLORS.fetch(text), described_class::COLORS.fetch(background))

        expect(ratio).to be >= 4.5
      end
    end

    described_class::FORBIDDEN_PAIRS.each do |text, background|
      it "forbids #{text} on #{background}, below 4.5:1" do
        ratio = described_class.contrast(described_class::COLORS.fetch(text), described_class::COLORS.fetch(background))

        expect(ratio).to be < 4.5
      end
    end
  end
end
