# frozen_string_literal: true

module Ruban
  # Single choice between a few options (Moi / Léa / Tom), built on radio
  # buttons so it works without JavaScript and with the keyboard.
  class SegmentedControlComponent < ApplicationComponent
    # Hover only tints unchecked options: a checked option stays Papier on
    # Encre, even hovered and focused (Papier on Kraft would be 1.1:1).
    LABEL = 'inline-flex min-h-11 cursor-pointer items-center rounded-full border border-trait bg-white px-4 ' \
            'text-sm font-medium text-encre peer-not-checked:hover:bg-kraft ' \
            'peer-checked:border-encre peer-checked:bg-encre peer-checked:font-semibold peer-checked:text-papier ' \
            'peer-focus-visible:outline-3 peer-focus-visible:outline-offset-2 peer-focus-visible:outline-encre'

    def initialize(name:, legend:, options:, selected: nil, id: nil)
      super()
      @name = name
      @legend = legend
      @options = options.map { |option| Array(option).values_at(0, -1) }
      @selected = selected&.to_s
      # Deterministic ids: pass id: when the same name appears twice on a page.
      @prefix = id || name.to_s.parameterize(separator: '_')
    end

    def call
      tag.fieldset(class: 'flex flex-col gap-1.5') do
        safe_join([tag.legend(@legend, class: 'mb-1.5 text-[13px] font-semibold text-encre'), choices])
      end
    end

    private

    def choices
      tag.div(class: 'flex flex-wrap gap-2') do
        safe_join(@options.each_with_index.map do |(value, text), index|
          choice(value.to_s, text, "#{@prefix}_#{index}")
        end)
      end
    end

    def choice(value, text, id)
      tag.div do
        safe_join([
                    tag.input(type: 'radio', name: @name, value: value, id: id, checked: value == @selected,
                              class: 'peer sr-only'),
                    tag.label(text, for: id, class: LABEL)
                  ])
      end
    end
  end
end
