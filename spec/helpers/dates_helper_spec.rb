# frozen_string_literal: true

require 'rails_helper'

RSpec.describe DatesHelper, type: :helper do
  let(:christmas_eve) { Date.new(2026, 12, 24) } # a Thursday
  let(:now) { Time.zone.local(2026, 12, 19, 15, 0) }

  describe '#long_date' do
    it 'writes the day of the week, the day and the month', locale: :fr do
      expect(helper.long_date(christmas_eve)).to eq('Jeudi 24 décembre')
    end

    it 'follows the English order', locale: :en do
      expect(helper.long_date(christmas_eve)).to eq('Thursday, December 24')
    end

    it 'accepts a time', locale: :fr do
      expect(helper.long_date(Time.zone.local(2027, 1, 1, 10))).to eq('Vendredi 1 janvier')
    end
  end

  # A number never wraps away from its unit: non-breaking space (U+00A0).
  describe '#time_ago' do
    context 'in French', locale: :fr do
      it 'says just now under a minute' do
        expect(helper.time_ago(now - 30.seconds, now: now)).to eq('à l’instant')
      end

      it 'counts minutes under an hour' do
        expect(helper.time_ago(now - 5.minutes, now: now)).to eq("il y a 5\u00A0min")
      end

      it 'counts hours under a day' do
        expect(helper.time_ago(now - 2.hours - 10.minutes, now: now)).to eq("il y a 2\u00A0h")
      end

      it 'says yesterday for the day before' do
        expect(helper.time_ago(now - 1.day - 2.hours, now: now)).to eq('hier')
      end

      it 'counts days within a week' do
        expect(helper.time_ago(now - 3.days, now: now)).to eq("il y a 3\u00A0jours")
      end

      it 'writes the date after a week' do
        expect(helper.time_ago(Time.zone.local(2026, 12, 2, 9), now: now)).to eq('2 déc.')
      end

      it 'adds the year of another year' do
        expect(helper.time_ago(Time.zone.local(2025, 12, 2, 9), now: now)).to eq('2 déc. 2025')
      end

      it 'says just now for a time in the future (clock skew)' do
        expect(helper.time_ago(now + 1.minute, now: now)).to eq('à l’instant')
      end
    end

    context 'in English', locale: :en do
      it 'writes the same steps in English' do
        expect(helper.time_ago(now - 10.seconds, now: now)).to eq('just now')
        expect(helper.time_ago(now - 5.minutes, now: now)).to eq("5\u00A0min ago")
        expect(helper.time_ago(now - 2.hours, now: now)).to eq("2\u00A0h ago")
        expect(helper.time_ago(now - 1.day - 2.hours, now: now)).to eq('yesterday')
        expect(helper.time_ago(now - 3.days, now: now)).to eq("3\u00A0days ago")
        expect(helper.time_ago(Time.zone.local(2026, 12, 2, 9), now: now)).to eq('Dec 2')
      end
    end

    it 'defaults to the current time', locale: :fr do
      travel_to(now) { expect(helper.time_ago(2.hours.ago)).to eq("il y a 2\u00A0h") }
    end
  end

  describe '#days_left' do
    let(:today) { Date.new(2026, 12, 17) }

    it 'writes J-7 in French', locale: :fr do
      expect(helper.days_left(christmas_eve, today: today)).to eq('J-7')
      expect(helper.days_left(today + 1, today: today)).to eq('J-1')
    end

    it 'says Jour J on the day', locale: :fr do
      expect(helper.days_left(today, today: today)).to eq('Jour J')
    end

    it 'counts the days to go in English, with plurals', locale: :en do
      expect(helper.days_left(christmas_eve, today: today)).to eq("7\u00A0days to go")
      expect(helper.days_left(today + 1, today: today)).to eq("1\u00A0day to go")
      expect(helper.days_left(today, today: today)).to eq('Today')
    end

    it 'returns nil once the date has passed', locale: :fr do
      expect(helper.days_left(today - 1, today: today)).to be_nil
    end

    it 'defaults to today', locale: :fr do
      travel_to(today.in_time_zone.change(hour: 12)) { expect(helper.days_left(christmas_eve)).to eq('J-7') }
    end
  end
end
