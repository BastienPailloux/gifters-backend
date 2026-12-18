# frozen_string_literal: true

module Ruban
  # Gift card of a list: thumbnail, title, "price · merchant" and an optional
  # status pill given as a slot:
  #
  #   render Ruban::GiftCardComponent.new(title: "Tasse", price: 32) do |card|
  #     card.with_status(status: :shared, collected: 60, goal: 120)
  #   end
  class GiftCardComponent < ApplicationComponent
    renders_one :status, StatusPillComponent

    def initialize(title:, price: nil, merchant: nil, href: nil, image_url: nil)
      super()
      @title = title
      @price = price
      @merchant = merchant
      @href = href
      @image_url = image_url
    end

    def call
      tag.article(class: 'relative flex items-center gap-3.5 rounded-ruban border border-trait bg-white p-3') do
        safe_join([render(ThumbnailComponent.new(image_url: @image_url)), details])
      end
    end

    private

    def details
      tag.div(class: 'flex min-w-0 flex-col items-start gap-1.5') do
        safe_join([title, subtitle, status].compact)
      end
    end

    def title
      tag.h3(class: 'text-base font-semibold text-encre') do
        # The whole card is clickable through the stretched link.
        @href ? link_to(@title, @href, class: 'after:absolute after:inset-0 after:rounded-ruban') : @title
      end
    end

    def subtitle
      parts = [(tag.span(t('ruban.amount', amount: amount(@price)), class: 'tabular-nums') if @price),
               @merchant].compact
      return if parts.empty?

      tag.p(safe_join(parts, ' · '), class: 'text-sm text-encre-pale')
    end
  end
end
