# frozen_string_literal: true

# The Ruban screens are written in French (tutoiement); locale switching
# comes with i18n (GIF-7). Not set in ApplicationController: the Devise
# controllers of the JSON API inherit from it and must keep their locale.
module FrenchLocale
  extend ActiveSupport::Concern

  included do
    around_action :use_french_locale
  end

  private

  def use_french_locale(&)
    I18n.with_locale(:fr, &)
  end
end
