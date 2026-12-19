# frozen_string_literal: true

module Ruban
  # "Inviter dans le cercle" (GIF-13), for the admins of a circle: the short link
  # gifters.fr/i/<code> with a copy button, its QR code (inline SVG, rqrcode), when it
  # expires, regenerate / disable it, and send it by e-mail. Without active link: a
  # button to create one. The circle screen (GIF-23) renders it in its side column.
  #
  #   render Ruban::InvitationLinkComponent.new(group: @group, invitation: @group.invitation_link)
  class InvitationLinkComponent < ApplicationComponent
    include DatesHelper

    def initialize(group:, invitation:)
      super()
      @group = group
      @invitation = invitation
    end

    private

    # Canonical origin (WEB_ORIGIN): the link and the QR code leave the screen.
    def url
      @url ||= helpers.short_invitation_url(@invitation.code, **WebOrigin.url_options)
    end

    def displayed_url
      url.sub(%r{\Ahttps?://}, '')
    end

    # Built from our own URL by rqrcode: no user input in the markup.
    def qr_code
      RQRCode::QRCode.new(url).as_svg(
        color: '1B1722', fill: 'FFFFFF', module_size: 4, offset: 16, use_path: true, viewbox: true,
        standalone: true, svg_attributes: { role: 'img', 'aria-label': t('ruban.invitation_link.qr_code'),
                                            class: 'size-44 rounded-2xl' }
      ).sub(/\A<\?xml[^>]*\?>/, '').html_safe
    end

    def expires_on
      long_date(@invitation.expires_at).downcase_first
    end
  end
end
