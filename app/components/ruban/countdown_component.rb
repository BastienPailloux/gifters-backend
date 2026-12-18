# frozen_string_literal: true

module Ruban
  # Days left before an occasion ("7 jours"), Beurre on Encre.
  class CountdownComponent < ApplicationComponent
    def initialize(days: nil, on: nil)
      super()
      raise ArgumentError, 'pass days: or on:' if days.nil? && on.nil?

      @days = days || (on.to_date - Date.current).to_i
    end

    def render?
      @days >= 0
    end

    def call
      tag.div(class: 'inline-flex size-16 shrink-0 flex-col items-center justify-center rounded-ruban ' \
                     'bg-encre text-beurre', role: 'img', 'aria-label': label) do
        @days.zero? ? today : remaining
      end
    end

    private

    def label
      @days.zero? ? t('ruban.countdown.today') : t('ruban.countdown.label', count: @days)
    end

    def today
      tag.span(t('ruban.countdown.today_short'), class: 'font-display text-[15px] font-extrabold leading-none')
    end

    def remaining
      safe_join([
                  tag.span(@days, class: 'font-display text-[26px] font-extrabold leading-none tabular-nums'),
                  tag.span(t('ruban.countdown.unit', count: @days), class: 'text-[11px] font-semibold')
                ])
    end
  end
end
