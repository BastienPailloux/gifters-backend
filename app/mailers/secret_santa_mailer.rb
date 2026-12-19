# frozen_string_literal: true

# Tirage au sort d'une occasion fait ou refait (GIF-12). Le message ne donne jamais la cible : il
# renvoie vers Gifters, où chacun ne voit que la sienne. Un enfant géré n'a pas d'e-mail : son
# parent est prévenu à sa place (Occasion::Draw#notify_draw).
class SecretSantaMailer < ApplicationMailer
  def drawn(occasion, user, redraw:)
    @user = user
    @occasion = occasion
    @group = occasion.group
    @redraw = redraw
    @url = dashboard_url(**WebOrigin.url_options)

    I18n.with_locale(locale_for(user)) do
      @budget = budget_text
      title = occasion.display_title
      mail(to: user.email, subject: redraw ? t('.subject_redraw', title: title) : t('.subject', title: title))
    end
  end

  private

  def budget_text
    return if @occasion.budget.blank?

    amount = ActiveSupport::NumberHelper.number_to_rounded(@occasion.budget, precision: 2,
                                                                             strip_insignificant_zeros: true)
    t('ruban.amount', amount: amount)
  end

  def locale_for(user)
    locale = user.locale.to_s
    I18n.available_locales.map(&:to_s).include?(locale) ? locale : I18n.default_locale
  end
end
