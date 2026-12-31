# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Ruban::CountdownComponent, type: :component, locale: :fr do
  it 'renders the number of days left, in beurre on encre' do
    render_inline(described_class.new(days: 7))

    expect(page).to have_css('[aria-label="Dans 7 jours"].bg-encre.text-beurre')
    expect(page).to have_css('.font-display', exact_text: '7')
    expect(page).to have_text('jours')
  end

  it 'uses the singular for one day' do
    render_inline(described_class.new(days: 1))

    expect(page).to have_css('[aria-label="Dans 1 jour"]')
  end

  it 'says today on the day itself' do
    render_inline(described_class.new(days: 0))

    expect(page).to have_css('[aria-label="Aujourd’hui"] .font-display', exact_text: 'Jour J')
  end

  it 'computes the days from a date' do
    travel_to Date.new(2026, 12, 18) do
      render_inline(described_class.new(on: Date.new(2026, 12, 25)))
    end

    expect(page).to have_css('[aria-label="Dans 7 jours"]')
  end

  describe 'with a date' do
    it 'lets the browser compute the days left in its own time zone' do
      travel_to Date.new(2026, 12, 18) do
        render_inline(described_class.new(on: Date.new(2026, 12, 25)))
      end

      expect(page).to have_css('[data-controller="countdown"][data-countdown-date-value="2026-12-25"]')
      expect(page).to have_css('[data-countdown-locale-value="fr"]')
      expect(page).to have_css('[data-countdown-target="number"]', exact_text: '7')
      expect(page).to have_css('[data-countdown-target="today"][hidden]', visible: :all)
    end

    it 'passes the translations to the browser' do
      travel_to(Date.new(2026, 12, 18)) { render_inline(described_class.new(on: Date.new(2026, 12, 25))) }

      labels = JSON.parse(page.find('[data-controller="countdown"]')['data-countdown-labels-value'])
      expect(labels).to eq(I18n.t('ruban.countdown.label', locale: :fr).stringify_keys
                                  .merge('today' => 'Aujourd’hui'))
      units = JSON.parse(page.find('[data-controller="countdown"]')['data-countdown-units-value'])
      expect(units).to eq('one' => 'jour', 'other' => 'jours')
    end

    it 'still renders, hidden, the day after in UTC: it may be the day itself in the browser' do
      travel_to Time.utc(2026, 12, 25, 3) do
        render_inline(described_class.new(on: Date.new(2026, 12, 24)))
      end

      expect(page).to have_css('[data-controller="countdown"][hidden]', visible: :all)
    end

    it 'renders nothing two days after, whatever the time zone' do
      travel_to Date.new(2026, 12, 26) do
        render_inline(described_class.new(on: Date.new(2026, 12, 24)))
      end

      expect(rendered_content).to be_empty
    end
  end

  it 'renders nothing once the date has passed' do
    render_inline(described_class.new(days: -1))

    expect(rendered_content).to be_empty
  end

  it 'requires days or a date' do
    expect { described_class.new }.to raise_error(ArgumentError)
  end

  it 'refuses both days and a date, which could contradict each other' do
    expect { described_class.new(days: 3, on: Date.new(2026, 12, 25)) }.to raise_error(ArgumentError)
  end
end
