# frozen_string_literal: true

module Ruban
  # Atom: rounded label ("Pour Léa · Noël", "Très envie", statuses...).
  class PillComponent < ApplicationComponent
    TONES = {
      outline: 'border border-trait bg-white text-encre',
      ruban: 'bg-ruban-pale text-ruban-encre',
      beurre: 'bg-beurre text-encre',
      sapin: 'bg-sapin-pale text-sapin',
      kraft: 'bg-kraft text-encre'
    }.freeze
    SIZES = { md: 'gap-2 px-3 py-1.5 text-sm', sm: 'gap-1.5 px-2.5 py-1 text-xs' }.freeze

    def initialize(tone: :outline, size: :md)
      super()
      @tone = TONES.fetch(tone.to_sym) { raise ArgumentError, "unknown tone: #{tone}" }
      @size = SIZES.fetch(size.to_sym) { raise ArgumentError, "unknown size: #{size}" }
    end

    def call
      tag.span(content, class: class_names('inline-flex items-center rounded-full font-medium', @tone, @size))
    end
  end
end
