# frozen_string_literal: true

# E-mails des rappels et notifications (GIF-16), design « Ruban », dans la langue de la personne.
# Une méthode par type de Notification (Notification::Channels::Email). Le contenu est relu et
# refiltré pour la personne au moment de l'envoi : s'il n'y a plus rien à dire (occasion passée,
# souhaits ou messages supprimés, discussion devenue invisible), aucun e-mail ne part.
#
# Chaque e-mail porte un lien de désinscription en un clic de son type, dans le message et dans
# l'en-tête List-Unsubscribe (RFC 8058 : le bouton « Se désabonner » du client mail).
class NotificationMailer < ApplicationMailer
  self.delivery_job = NotificationDeliveryJob
  layout 'notification_mailer'
  helper DatesHelper, NotificationMailerHelper

  MAX_MESSAGES = 5

  def occasion_reminder(notification)
    return unless wanted?(notification)

    @occasion = notification.subject
    @days = @occasion.days_until
    return if @days < 1

    @group = @occasion.group
    @url = dashboard_url(**WebOrigin.url_options)
    deliver(notification) { t('.subject', title: @occasion.display_title, count: @days) }
  end

  def new_wishes(notification)
    return unless wanted?(notification)

    since, before = notification.data.values_at('since', 'before').map { |time| Time.zone.parse(time) }
    @entries = Notification::NewWishesDigest.entries(notification.user, since: since, before: before)
    return if @entries.empty?

    @url = dashboard_url(**WebOrigin.url_options)
    deliver(notification) { t('.subject', count: @entries.sum(&:count)) }
  end

  def discussion(notification)
    @gift_idea = notification.subject
    return unless wanted?(notification) && @gift_idea.discussion_visible_to?(notification.user)

    @comments = Notification::Discussion.comments_for(notification)
    return if @comments.empty?

    @url = gift_idea_comments_url(@gift_idea, **WebOrigin.url_options)
    deliver(notification) { t('.subject', title: @gift_idea.title, count: @comments.size) }
  end

  private

  # L'interrupteur a pu être coupé entre l'enregistrement et l'envoi.
  def wanted?(notification)
    Notification.enabled_for?(notification.user, notification.kind)
  end

  def deliver(notification)
    @user = notification.user
    @preference = notification.kind
    I18n.with_locale(locale_for(@user)) do
      unsubscribe_links
      mail(to: @user.email, subject: yield)
    end
  end

  # Lien en un clic dans le pied du message et pour le bouton « Se désabonner » du client mail.
  def unsubscribe_links
    @unsubscribe_url = unsubscribe_url(token: @user.unsubscribe_token, type: @preference, **WebOrigin.url_options)
    @settings_url = notification_settings_url(**WebOrigin.url_options)
    headers['List-Unsubscribe'] = "<#{@unsubscribe_url}>"
    headers['List-Unsubscribe-Post'] = 'List-Unsubscribe=One-Click'
  end

  def locale_for(user)
    locale = user.locale.to_s
    I18n.available_locales.map(&:to_s).include?(locale) ? locale : I18n.default_locale
  end
end
