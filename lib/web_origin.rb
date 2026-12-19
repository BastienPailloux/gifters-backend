# frozen_string_literal: true

# Origin of the web UI (NEW_UI), e.g. https://gifters.fr, from WEB_ORIGIN.
#
# Single source for every URL that brings the user back to the web UI: the
# OmniAuth callbacks (redirect_uri sent to Google / Apple) and the links of
# the e-mails (magic link, confirmation, password reset). Otherwise they
# would follow the Host header or the mailer host (APPLICATION_HOST, the API
# host), and the session cookie could end up on another domain.
module WebOrigin
  def self.url
    ENV.fetch('WEB_ORIGIN', nil).presence&.chomp('/')
  end

  # Options for the url helpers (host, protocol, port), empty when unset:
  # the default URL options apply (development, test).
  def self.url_options
    return {} unless url

    uri = URI.parse(url)
    { host: uri.host, protocol: uri.scheme, port: (uri.port unless uri.port == uri.default_port) }.compact
  end
end
