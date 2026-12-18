# frozen_string_literal: true

module Ruban
  # Atom: 48 px text field of the charte. Label it with a <label for=id>.
  class InputComponent < ApplicationComponent
    CLASSES = 'h-12 min-w-0 rounded-ruban border border-trait bg-white px-3.5 text-[15px] text-encre ' \
              'placeholder:text-encre-pale'

    def initialize(name:, type: :text, value: nil, **html_options)
      super()
      @name = name
      @type = type
      @value = value
      @html_options = html_options
    end

    def call
      tag.input(type: @type, name: @name, value: @value, **@html_options,
                class: class_names(CLASSES, @html_options[:class]))
    end
  end
end
