# frozen_string_literal: true

require 'erb'

# Rack middleware in front of the OmniAuth strategies (/auth/*).
#
# - While NEW_UI is off, /auth/* answers 404 like the rest of the web UI
#   (OmniAuth runs before the router, so the route constraint cannot hide it).
# - Sign in with Apple returns with a cross-site POST (response_mode=form_post):
#   the browser does not send the SameSite=Lax session cookie with it, so
#   OmniAuth cannot check its state and fails. The first POST is answered with
#   a page that re-submits the same fields to the same URL from our origin,
#   with the session cookie this time.
class OmniauthGate
  PATH_PREFIX = '/auth/'
  APPLE_CALLBACK_PATH = '/auth/apple/callback'
  BOUNCED_PARAM = '_bounced'

  def initialize(app)
    @app = app
  end

  def call(env)
    request = Rack::Request.new(env)
    return @app.call(env) unless request.path.start_with?(PATH_PREFIX)
    return not_found unless NewUi.enabled?
    return bounce(request) if apple_form_post?(request)

    @app.call(env)
  end

  private

  def apple_form_post?(request)
    request.post? && request.path == APPLE_CALLBACK_PATH && !request.POST.key?(BOUNCED_PARAM)
  end

  def not_found
    [404, { 'content-type' => 'text/plain; charset=utf-8' }, ['Not Found']]
  end

  def bounce(request)
    fields = request.POST.merge(BOUNCED_PARAM => '1').map do |name, value|
      %(<input type="hidden" name="#{h(name)}" value="#{h(value)}">)
    end
    [200, { 'content-type' => 'text/html; charset=utf-8', 'cache-control' => 'no-store' }, [<<~HTML]]
      <!DOCTYPE html>
      <html lang="fr">
        <head><meta charset="utf-8"><meta name="robots" content="noindex"><title>Gifters</title></head>
        <body>
          <form id="apple-callback" method="post" action="#{h(APPLE_CALLBACK_PATH)}">
            #{fields.join}
            <noscript><button type="submit">Continuer</button></noscript>
          </form>
          <script>document.getElementById("apple-callback").submit();</script>
        </body>
      </html>
    HTML
  end

  def h(value)
    ERB::Util.html_escape(value.is_a?(String) ? value : value.to_s)
  end
end
