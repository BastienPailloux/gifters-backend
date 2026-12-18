# frozen_string_literal: true

module Ruban
  # "Le secret se voit": hatched band on top of everything the recipient
  # cannot see. Pass hidden_from: "Paul", or a custom message as content.
  class SecretBandComponent < ApplicationComponent
    def initialize(hidden_from: nil)
      super()
      @hidden_from = hidden_from
    end

    def call
      tag.div(role: 'note',
              class: 'bg-hachures-secret flex min-h-11 items-center gap-2 rounded-ruban px-3.5 py-2.5 ' \
                     'text-sm font-medium text-encre') do
        safe_join([render(IconComponent.new(:eye_off, size: 18, classes: 'shrink-0')), message])
      end
    end

    private

    def message
      content.presence || t('ruban.secret_band.hidden_from', names: @hidden_from)
    end
  end
end
