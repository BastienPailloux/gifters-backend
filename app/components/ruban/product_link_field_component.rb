# frozen_string_literal: true

module Ruban
  # "Coller le lien d'un produit" field with its submit button.
  class ProductLinkFieldComponent < ApplicationComponent
    def initialize(url:, name: 'url', value: nil, method: :post, id: nil)
      super()
      @url = url
      @name = name
      @value = value
      @method = method
      # Deterministic id: pass id: when the field appears twice on a page.
      @field_id = id || "product_link_#{name.to_s.parameterize(separator: '_')}"
    end

    def call
      form_with(url: @url, method: @method, class: 'flex gap-2') do
        safe_join([
                    label_tag(@field_id, t('ruban.product_link_field.label'), class: 'sr-only'),
                    render(InputComponent.new(name: @name, type: :url, value: @value, id: @field_id, required: true,
                                              autocomplete: 'off', inputmode: 'url', class: 'flex-1',
                                              placeholder: t('ruban.product_link_field.placeholder'))),
                    submit_button
                  ])
      end
    end

    private

    def submit_button
      # Square-ish corners to match the field next to it.
      render(ButtonComponent.new(type: :submit, class: 'rounded-ruban! px-4 text-[15px]!')
        .with_content(t('ruban.product_link_field.submit')))
    end
  end
end
