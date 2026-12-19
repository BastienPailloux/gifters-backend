# frozen_string_literal: true

module Ruban
  # Atom: text field of the charte, 48 px with 16 px corners, or a 44 px pill next to its
  # button (shape: :pill, a message field). Label it with a <label for=id>.
  class InputComponent < ApplicationComponent
    BASE = 'min-w-0 border text-[15px] text-encre placeholder:text-encre-pale'
    SHAPES = {
      field: 'h-12 rounded-ruban border-trait bg-white px-3.5',
      pill: 'h-11 rounded-full border-[#D9D1C5] bg-papier px-4'
    }.freeze

    def initialize(name:, type: :text, value: nil, shape: :field, **html_options)
      super()
      @name = name
      @type = type
      @value = value
      @shape = SHAPES.fetch(shape.to_sym)
      @html_options = html_options
    end

    def call
      tag.input(type: @type, name: @name, value: @value, **@html_options,
                class: class_names(BASE, @shape, @html_options[:class]))
    end
  end
end
