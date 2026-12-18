# frozen_string_literal: true

module Ruban
  # Overlapping avatars (participants of a shared gift, members of a circle).
  class AvatarStackComponent < ApplicationComponent
    def initialize(names:, max: 3)
      super()
      raise ArgumentError, 'max must be at least 1' if max < 1

      @names = Array(names).map(&:to_s)
      @max = max
    end

    def render?
      @names.any?
    end

    def call
      # One image labelled by every name: the avatars themselves are decorative.
      tag.div(role: 'img', 'aria-label': @names.join(', '), class: 'flex') do
        safe_join(avatars + [overflow].compact)
      end
    end

    private

    def avatars
      @names.first(@max).each_with_index.map do |name, index|
        render(AvatarComponent.new(name: name, decorative: true, class: ('-ml-2' if index.positive?)))
      end
    end

    def overflow
      hidden = @names.size - @max
      return unless hidden.positive?

      counter = t('ruban.avatar_stack.more', count: hidden)
      render(AvatarComponent.new(name: @names.last(hidden).join(', '), tone: :kraft, decorative: true, class: '-ml-2')
        .with_content(counter))
    end
  end
end
