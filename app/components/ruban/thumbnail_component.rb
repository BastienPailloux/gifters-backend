# frozen_string_literal: true

module Ruban
  # Atom: square product thumbnail, the image or a Ruban icon on Kraft.
  class ThumbnailComponent < ApplicationComponent
    SIZES = { sm: ['size-14', 28], md: ['size-20', 40] }.freeze

    def initialize(image_url: nil, icon: :gift, size: :md)
      super()
      @image_url = image_url
      @icon = icon
      @size_class, @icon_size = SIZES.fetch(size.to_sym) { raise ArgumentError, "unknown size: #{size}" }
    end

    def call
      tag.div(class: class_names('flex shrink-0 items-center justify-center overflow-hidden rounded-ruban ' \
                                 'bg-kraft text-ruban', @size_class)) do
        if @image_url
          image_tag(@image_url, alt: '', class: 'size-full object-cover')
        else
          render(IconComponent.new(@icon, size: @icon_size, stroke_width: 1.8))
        end
      end
    end
  end
end
