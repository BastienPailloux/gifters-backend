# frozen_string_literal: true

module Ruban
  # Inline, decorative SVG icon (24x24 stroke icons) in the current text color.
  class IconComponent < ApplicationComponent
    PATHS = {
      gift: 'M3 8h18v13H3zM12 8v13M3 12h18M12 8c-2-5-7-5-6-1 .5 2 4 1.5 6 1zM12 8c2-5 7-5 6-1-.5 2-4 1.5-6 1z',
      link: 'M10 14a5 5 0 007.07 0l3-3a5 5 0 00-7.07-7.07l-1.5 1.5' \
            'M14 10a5 5 0 00-7.07 0l-3 3a5 5 0 007.07 7.07l1.5-1.5',
      eye_off: 'M3 3l18 18M10.6 10.6a2 2 0 002.8 2.8M9.9 5.1A9.8 9.8 0 0112 5c5 0 9 4.5 10 7a13 13 0 01-3.2 4.2' \
               'M6.6 6.6A13 13 0 002 12c1 2.5 5 7 10 7a9.6 9.6 0 004.4-1',
      plus: 'M12 5v14M5 12h14',
      close: 'M6 6l12 12M18 6L6 18',
      back: 'M15 5l-7 7 7 7',
      arrow_right: 'M5 12h14M13 6l6 6-6 6',
      lock: 'M4 11h16v10H4zM8 11V7a4 4 0 018 0v4',
      share: 'M4 12v7a2 2 0 002 2h12a2 2 0 002-2v-7M16 6l-4-4-4 4M12 2v14',
      check: 'M5 12.5l4.5 4.5L19 7.5',
      alert: 'M12 7v6M12 17h.01',
      clock: 'M12 21a8 8 0 100-16 8 8 0 000 16zM12 9v4l2 2M9 2h6',
      info: 'M12 11v6M12 7h.01'
    }.freeze

    def initialize(name, size: 20, stroke_width: 2, classes: nil)
      super()
      @path = PATHS.fetch(name.to_sym) { raise ArgumentError, "unknown icon: #{name}" }
      @size = size
      @stroke_width = stroke_width
      @classes = classes
    end

    def call
      tag.svg(tag.path(d: @path),
              width: @size, height: @size, viewBox: '0 0 24 24', fill: 'none', stroke: 'currentColor',
              'stroke-width': @stroke_width, 'stroke-linecap': 'round', 'stroke-linejoin': 'round',
              'aria-hidden': 'true', focusable: 'false', class: @classes)
    end
  end
end
