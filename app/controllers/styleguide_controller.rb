# frozen_string_literal: true

# Living styleguide of the Ruban design system (routed in development and
# test only, see StyleguideConstraint).
class StyleguideController < ApplicationController
  COLOR_NAMES = {
    ruban: 'Ruban', ruban_fonce: 'Ruban foncé', ruban_encre: 'Ruban encre', ruban_pale: 'Ruban pâle',
    beurre: 'Beurre', beurre_pale: 'Beurre pâle', encre: 'Encre', encre_douce: 'Encre douce',
    encre_pale: 'Encre pâle', sapin: 'Sapin', sapin_pale: 'Sapin pâle', papier: 'Papier', kraft: 'Kraft',
    trait: 'Trait', blanc: 'Blanc'
  }.freeze

  helper_method :color_name

  # The charte is written in French; full locale switching comes with i18n (GIF-7).
  around_action :use_french

  def show
    @colors = Ruban::Palette::COLORS
    @pairs = contrast_rows(Ruban::Palette::TEXT_PAIRS, allowed: true) +
             contrast_rows(Ruban::Palette::FORBIDDEN_PAIRS, allowed: false)
  end

  private

  def use_french(&)
    I18n.with_locale(:fr, &)
  end

  def color_name(key)
    COLOR_NAMES.fetch(key)
  end

  def contrast_rows(pairs, allowed:)
    pairs.map do |text, background|
      ratio = Ruban::Palette.contrast(@colors.fetch(text), @colors.fetch(background))
      { text: text, background: background, ratio: ratio.floor(2), allowed: allowed }
    end
  end
end
