# frozen_string_literal: true

module Ruban
  # Atom: progress bar (shared gift pot, people with a gift...).
  # Without a label it is decorative (e.g. the gauge of a pill that already
  # states the amounts). tone :encre is for Beurre surfaces.
  class ProgressBarComponent < ApplicationComponent
    TONES = {
      ruban: { track: 'bg-kraft', fill: 'bg-ruban' },
      encre: { track: 'bg-encre/15', fill: 'bg-encre' }
    }.freeze
    SIZES = { md: 'h-2.5', xs: 'h-1.5 w-10' }.freeze

    def self.percent(value, max)
      return 0 unless max.to_f.positive?

      (value.to_f / max * 100).clamp(0, 100).round
    end

    def initialize(value:, max:, label: nil, tone: :ruban, size: :md)
      super()
      # Same bounds for the fill and for what assistive technology announces.
      @max = tidy([max.to_f, 0].max)
      @value = tidy(value.to_f.clamp(0, @max))
      @label = label
      @tone = TONES.fetch(tone.to_sym) { raise ArgumentError, "unknown tone: #{tone}" }
      @size = SIZES.fetch(size.to_sym) { raise ArgumentError, "unknown size: #{size}" }
    end

    def call
      # A span (display: block) so the bar is valid inside inline elements, e.g. a pill.
      tag.span(class: class_names('block overflow-hidden rounded-full', @tone[:track], @size), **accessibility) do
        tag.span(class: "block h-full rounded-full #{@tone[:fill]}",
                 style: "width: #{self.class.percent(@value, @max)}%")
      end
    end

    private

    # 90.0 -> 90, 12.5 stays 12.5 (aria-valuenow="90", not "90.0").
    def tidy(number)
      number == number.to_i ? number.to_i : number
    end

    def accessibility
      return { 'aria-hidden': 'true' } if @label.nil?

      { role: 'progressbar', 'aria-label': @label, 'aria-valuemin': 0, 'aria-valuemax': @max,
        'aria-valuenow': @value }
    end
  end
end
