# frozen_string_literal: true

module Ruban
  # Buttons of the charte. Keep a single :primary (Ruban red) per screen:
  # the red signals THE action (reserve, add, take part).
  class ButtonComponent < ApplicationComponent
    BASE = 'inline-flex min-h-11 cursor-pointer items-center justify-center gap-2 font-semibold transition-colors ' \
           'disabled:cursor-not-allowed disabled:opacity-50'
    VARIANTS = {
      primary: 'h-12 rounded-full bg-ruban px-6 text-base text-white hover:bg-ruban-fonce',
      secondary: 'h-12 rounded-full border-2 border-encre bg-white px-6 text-base text-encre hover:bg-kraft',
      text: 'h-11 text-[15px] text-ruban hover:text-ruban-fonce',
      # Compact action next to a field (Envoyer), never the main action of the screen
      ink: 'h-11 rounded-full bg-encre px-[18px] text-sm text-papier hover:bg-encre-douce'
    }.freeze

    def initialize(variant: :primary, href: nil, type: :button, icon: nil, **html_options)
      super()
      @classes = VARIANTS.fetch(variant.to_sym) { raise ArgumentError, "unknown variant: #{variant}" }
      @href = href
      @type = type
      @icon = icon
      @html_options = html_options
    end

    def call
      body = safe_join([(render(IconComponent.new(@icon, size: 18)) if @icon), content].compact)
      options = @html_options.merge(class: class_names(BASE, @classes, @html_options[:class]))

      # A link cannot be disabled: a disabled action renders as a disabled button.
      if @href && !options[:disabled]
        link_to(body, @href, **options)
      else
        tag.button(body, type: @type, **options)
      end
    end
  end
end
