# frozen_string_literal: true

# Base class for all view components of the HTML UI.
class ApplicationComponent < ViewComponent::Base
  private

  # Amount in the current locale without useless decimals: 32, 12,5, 89,99.
  def amount(value)
    helpers.number_with_precision(value, precision: 2, strip_insignificant_zeros: true)
  end
end
