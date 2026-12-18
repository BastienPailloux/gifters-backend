# frozen_string_literal: true

module Ruban
  # Round avatar with initials. The tone is derived from the name so a person
  # keeps the same color everywhere. Content replaces the initials ("+2").
  class AvatarComponent < ApplicationComponent
    TONES = {
      sapin: 'bg-sapin text-white',
      encre: 'bg-encre text-beurre',
      ruban: 'bg-ruban text-white',
      beurre: 'bg-beurre text-encre',
      kraft: 'bg-kraft text-encre'
    }.freeze
    AUTO_TONES = %i[sapin encre ruban beurre].freeze
    BASE = 'inline-flex shrink-0 select-none items-center justify-center rounded-full border-2 border-white ' \
           'font-semibold'
    SIZES = { sm: 'size-8 text-[13px]', md: 'size-9 text-sm', lg: 'size-11 text-base' }.freeze

    def initialize(name:, tone: nil, size: :sm, decorative: false, **html_options)
      super()
      @name = name.to_s.strip
      @tone = TONES.fetch((tone || tone_for(@name)).to_sym)
      @size = SIZES.fetch(size.to_sym)
      @decorative = decorative
      @html_options = html_options
    end

    def call
      tag.span(content.presence || initials, **@html_options, **accessibility,
                                      class: class_names(BASE, @tone, @size, @html_options[:class]))
    end

    private

    def accessibility
      @decorative ? { 'aria-hidden': 'true' } : { role: 'img', 'aria-label': @name }
    end

    def initials
      words = @name.split(/\s+/)
      return '?' if words.empty?

      [words.first, (words.last if words.size > 1)].compact.map { |word| word[0].upcase }.join
    end

    def tone_for(name)
      AUTO_TONES[name.downcase.sum % AUTO_TONES.size]
    end
  end
end
