# frozen_string_literal: true

require 'rails_helper'

RSpec.describe PublicListsHelper, type: :helper do
  describe '#safe_wish_url' do
    it 'keeps http and https links' do
      expect(helper.safe_wish_url('http://exemple.fr/a')).to eq('http://exemple.fr/a')
      expect(helper.safe_wish_url('https://exemple.fr/a')).to eq('https://exemple.fr/a')
    end

    it 'drops other schemes and blanks' do
      expect(helper.safe_wish_url('javascript:alert(1)')).to be_nil
      expect(helper.safe_wish_url('data:text/html,x')).to be_nil
      expect(helper.safe_wish_url('')).to be_nil
      expect(helper.safe_wish_url(nil)).to be_nil
    end
  end
end
