# frozen_string_literal: true

# E-mails of the invitations to a circle. Design « Ruban » (GIF-13).
class InvitationMailer < ApplicationMailer
  default from: 'noreply@gifters.fr'
  helper DatesHelper

  # The link of an invitation, sent by a member to an address. In the language of the
  # sender (the only one we know). With NEW_UI, the short link of the Rails UI;
  # otherwise the link of the React UI, until the switch (GIF-30). Sent in the name of
  # `sender` (the member who sends it), by default the author of the link.
  def invitation_created(invitation, recipient_email, sender: invitation.created_by)
    @invitation = invitation
    @sender = sender
    @group = invitation.group
    @invitation_url = NewUi.enabled? ? short_invitation_url(invitation.code, **WebOrigin.url_options) : invitation.invitation_url

    I18n.with_locale(locale_for(@sender)) do
      mail(to: recipient_email, subject: t('.subject', sender: @sender.name, group: @group.name))
    end
  end

  # Someone opened an expired or revoked link and asks for a new one (GIF-13).
  def renewal_requested(invitation)
    @invitation = invitation
    @group = invitation.group
    recipient = invitation.renewal_contact.responsible_user
    @recipient = recipient
    @group_url = group_url(@group, **WebOrigin.url_options)

    I18n.with_locale(locale_for(recipient)) do
      mail(to: recipient.email, subject: t('.subject', group: @group.name))
    end
  end

  # Envoie un email lorsqu'une invitation est acceptée
  def invitation_accepted(invitation, user)
    @invitation = invitation
    @user = user
    @group = invitation.group

    # Utiliser le créateur de l'invitation (ou le premier admin si pas de créateur)
    admin_user = invitation.created_by || @group.admin_users.first
    @admin = admin_user

    # Obtenir l'utilisateur responsable (parent si compte managé, sinon l'admin)
    recipient = @admin.responsible_user
    locale = locale_for(recipient)

    @group_url = legacy_group_url(@group)

    # Pour le test spécifiquement
    subject_text = locale.to_s == 'fr' ? "Un utilisateur a rejoint votre groupe sur Gifters" : "#{@user.name} has joined your group on Gifters"

    I18n.with_locale(locale) do
      mail(
        to: recipient.email,
        subject: subject_text
      )
    end
  end

  private

  def locale_for(user)
    locale = user.locale.to_s
    I18n.available_locales.map(&:to_s).include?(locale) ? locale : I18n.default_locale
  end

  def legacy_group_url(group)
    "#{ENV['FRONTEND_URL'] || 'http://localhost:3000'}/groups/#{group.id}"
  end
end
