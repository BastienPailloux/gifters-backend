# frozen_string_literal: true

require 'rails_helper'
require 'i18n/tasks'

# Same checks as `bundle exec i18n-tasks missing` / `unused` (config/i18n-tasks.yml).
RSpec.describe 'I18n' do
  let(:i18n) { I18n::Tasks::BaseTask.new }

  it 'does not have missing keys' do
    missing_keys = i18n.missing_keys
    expect(missing_keys).to be_empty,
                            "Missing #{missing_keys.leaves.count} i18n keys, run `i18n-tasks missing' to show them"
  end

  it 'does not have unused keys' do
    unused_keys = i18n.unused_keys
    expect(unused_keys).to be_empty,
                           "#{unused_keys.leaves.count} unused i18n keys, run `i18n-tasks unused' to show them"
  end

  # rails-i18n pluralization rules: "0 jour" in French, "0 days" in English.
  it 'uses the plural rules of each locale' do
    expect(I18n.t('dates.time_ago.days', count: 0, locale: :fr)).to eq("il y a 0\u00A0jour")
    expect(I18n.t('dates.time_ago.days', count: 2, locale: :fr)).to eq("il y a 2\u00A0jours")
    expect(I18n.t('dates.time_ago.days', count: 0, locale: :en)).to eq("0\u00A0days ago")
  end

  it 'does not have inconsistent interpolations' do
    error_message = "#{i18n.inconsistent_interpolations.leaves.count} i18n keys have inconsistent interpolations.\n" \
                    "Run `i18n-tasks check-consistent-interpolations' to show them"
    expect(i18n.inconsistent_interpolations).to be_empty, error_message
  end
end
