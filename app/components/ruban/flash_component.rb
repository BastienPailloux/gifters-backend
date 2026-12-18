# frozen_string_literal: true

module Ruban
  # One flash message of the charte: a short title in the past tense, then a
  # useful sentence. Success (Sapin) and info (Encre) leave after 5 s, a Beurre
  # bar showing the time left (paused on hover and focus); an error (Ruban) or
  # a reminder (Beurre) stays until closed. Behaviour: flash_controller.js.
  class FlashComponent < ApplicationComponent
    DEFAULT_DURATION = 5000

    TONES = {
      success: { role: 'status', icon: :check, classes: 'bg-sapin text-white', body: 'text-sapin-pale',
                 badge: 'bg-white/15', auto_dismiss: true },
      error: { role: 'alert', icon: :alert, classes: 'bg-ruban text-white', body: 'text-white',
               badge: 'bg-white/20', auto_dismiss: false },
      reminder: { role: 'status', icon: :clock, classes: 'bg-beurre text-encre', body: 'text-encre',
                  badge: 'bg-encre/10', auto_dismiss: false },
      info: { role: 'status', icon: :info, classes: 'bg-encre text-papier', body: 'text-papier',
              badge: 'bg-papier/10 text-beurre', auto_dismiss: true }
    }.freeze

    # rubocop:disable-next Metrics/ParameterLists -- each one is a distinct, optional part of the message
    def initialize(tone:, title:, body: nil, action_label: nil, action_href: nil, duration: :default,
                   classes: nil)
      super()
      @tone = TONES.fetch(tone.to_sym) { raise ArgumentError, "unknown tone: #{tone}" }
      @title = title
      @body = body
      @action_label = action_label
      @action_href = action_href
      @duration = duration == :default ? default_duration : duration
      @classes = classes
    end

    def call
      tag.div(role: @tone[:role], class: container_classes, data: data_attributes) do
        safe_join([badge, text, action, close_button, timer].compact)
      end
    end

    private

    def default_duration
      DEFAULT_DURATION if @tone[:auto_dismiss]
    end

    def container_classes
      class_names('group relative flex w-full items-start gap-3 overflow-hidden rounded-[18px] py-3.5 pr-3.5 pl-4',
                  @tone[:classes], @classes)
    end

    def data_attributes
      { controller: 'flash', flash_duration_value: @duration,
        action: 'touchstart->flash#touchStart touchend->flash#touchEnd' }.compact
    end

    def badge
      tag.span(render(IconComponent.new(@tone[:icon], size: 18, stroke_width: 2.5)),
               class: "flex size-8 shrink-0 items-center justify-center rounded-full #{@tone[:badge]}")
    end

    def text
      tag.div(class: 'min-w-0 flex-1 self-center') do
        safe_join([tag.strong(@title, class: 'block text-[15px] font-semibold'),
                   (tag.span(@body, class: "block text-sm #{@tone[:body]}") if @body.present?)].compact)
      end
    end

    def action
      return if @action_label.blank? || @action_href.blank?

      link_to(@action_label, @action_href,
              class: 'inline-flex min-h-8 shrink-0 items-center px-0.5 text-sm font-semibold underline')
    end

    def close_button
      tag.button(render(IconComponent.new(:close, size: 16, stroke_width: 2.2)),
                 type: 'button', 'aria-label': t('ruban.flash.close'), data: { action: 'flash#dismiss' },
                 class: 'flex size-8 shrink-0 items-center justify-center rounded-full hover:bg-current/10')
    end

    def timer
      return unless @duration

      # Not group-hover: Tailwind v4 wraps it in @media (hover: hover), which some
      # browsers with a mouse do not report (headless Chrome on Linux).
      tag.span(class: 'absolute bottom-0 left-0 h-1 w-full animate-flash-timer bg-beurre ' \
                      '[.group:hover_&]:[animation-play-state:paused] group-focus-within:[animation-play-state:paused]',
               data: { flash_target: 'timer', action: 'animationend->flash#dismiss' }, 'aria-hidden': 'true')
    end
  end
end
