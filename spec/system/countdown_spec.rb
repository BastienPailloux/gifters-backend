# frozen_string_literal: true

require 'rails_helper'

# The server stays in UTC: the countdown is computed by the browser, in its
# own time zone and from its own clock.
RSpec.describe 'Countdown', type: :system do
  def browse_from(time_zone, at:)
    browser = page.driver.browser
    browser.page.command('Emulation.setTimezoneOverride', timezoneId: time_zone)
    browser.evaluate_on_new_document(<<~JS)
      (() => {
        const fixed = #{(at.to_f * 1000).to_i};
        const RealDate = Date;
        class FixedDate extends RealDate {
          constructor(...args) { super(...(args.length ? args : [fixed])); }
          static now() { return fixed; }
        }
        window.Date = FixedDate;
      })();
    JS
  end

  def countdown
    find('#sg-countdown-date [data-controller="countdown"]')
  end

  it 'counts from the local date in Paris just after midnight' do
    at = Time.utc(2026, 12, 18, 23, 34) # 00h34 le 19/12 à Paris
    browse_from('Europe/Paris', at: at)

    travel_to(at) { visit '/styleguide' } # Christmas Eve: 2026-12-24

    expect(countdown['aria-label']).to eq('Dans 5 jours')
    expect(countdown).to have_css('[data-countdown-target="number"]', exact_text: '5')
  end

  it 'counts from the local date west of UTC, still the day before' do
    at = Time.utc(2026, 12, 24, 5) # 21h le 23/12 à Los Angeles
    browse_from('America/Los_Angeles', at: at)

    travel_to(at) { visit '/styleguide' }

    expect(countdown['aria-label']).to eq('Dans 1 jour')
    expect(countdown).to have_css('[data-countdown-target="unit"]', exact_text: 'jour')
  end

  it 'says today on the local day itself, even when UTC is already past it' do
    at = Time.utc(2026, 12, 25, 5) # 21h le 24/12 à Los Angeles
    browse_from('America/Los_Angeles', at: at)

    travel_to(at) { visit '/styleguide' }

    expect(countdown['aria-label']).to eq('Aujourd’hui')
    expect(countdown).to have_css('[data-countdown-target="today"]', exact_text: 'Jour J')
  end

  it 'shows next year\'s Christmas Eve in the styleguide once this one is over' do
    at = Time.utc(2026, 12, 27, 9)
    browse_from('Europe/Paris', at: at)

    travel_to(at) { visit '/styleguide' }

    expect(countdown['aria-label']).to eq('Dans 362 jours')
  end

  it 'hides the countdown once the local date has passed' do
    at = Time.utc(2026, 12, 25, 9) # 10h le 25/12 à Paris
    browse_from('Europe/Paris', at: at)

    travel_to(at) { visit '/styleguide' }

    expect(page).to have_no_css('#sg-countdown-date [data-controller="countdown"]')
  end
end
