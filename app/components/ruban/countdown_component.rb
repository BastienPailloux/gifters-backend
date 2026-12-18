# frozen_string_literal: true

module Ruban
  # Days left before an occasion ("7 jours"), Beurre on Encre.
  #
  # With `days:` the number is rendered as is. With `on:` the server stays in
  # UTC and only renders a provisional number: the `countdown` Stimulus
  # controller recomputes it from the browser's local date, in its own time
  # zone. The local date is at most one day away from the UTC one, so a date
  # passed yesterday in UTC is still rendered (hidden): it may be the day itself
  # for the browser.
  class CountdownComponent < ApplicationComponent
    def initialize(days: nil, on: nil)
      super()
      raise ArgumentError, 'pass days: or on:, not both' if days.nil? == on.nil?

      @on = on&.to_date
      @days = days || (@on - Date.current).to_i
    end

    def render?
      @days >= (@on ? -1 : 0)
    end

    def call
      tag.div(class: 'inline-flex size-16 shrink-0 flex-col items-center justify-center rounded-ruban ' \
                     'bg-encre text-beurre', role: 'img', 'aria-label': label, hidden: @days.negative?,
              data: (countdown_data if @on)) do
        states
      end
    end

    private

    # A date: both states are rendered, the browser shows the right one.
    def states
      return safe_join([today(hidden: !@days.zero?), remaining]) if @on

      @days.zero? ? today : remaining
    end

    def countdown_data
      {
        controller: 'countdown',
        countdown_date_value: @on.iso8601,
        countdown_locale_value: I18n.locale,
        countdown_labels_value: {
          one: t('ruban.countdown.label.one'), other: t('ruban.countdown.label.other'),
          today: t('ruban.countdown.today')
        }.to_json,
        countdown_units_value: { one: t('ruban.countdown.unit.one'), other: t('ruban.countdown.unit.other') }.to_json
      }
    end

    def label
      @days.zero? ? t('ruban.countdown.today') : t('ruban.countdown.label', count: @days.clamp(0..))
    end

    def today(hidden: false)
      tag.span(t('ruban.countdown.today_short'), class: 'font-display text-[15px] font-extrabold leading-none',
                                                 hidden: hidden, data: { countdown_target: 'today' })
    end

    def remaining
      count = @days.clamp(0..)
      tag.span(class: 'contents', hidden: @on && @days <= 0, data: { countdown_target: 'remaining' }) do
        safe_join([
                    tag.span(count, class: 'font-display text-[26px] font-extrabold leading-none tabular-nums',
                                    data: { countdown_target: 'number' }),
                    tag.span(t('ruban.countdown.unit', count: count), class: 'text-[11px] font-semibold',
                                                                      data: { countdown_target: 'unit' })
                  ])
      end
    end
  end
end
