# frozen_string_literal: true

OmniAuth.config.logger = Rails.logger

# Production: callback URLs (redirect_uri sent to Google / Apple) built from
# this origin, e.g. https://gifters.fr, not from the Host header of the request.
full_host = ENV.fetch('OMNIAUTH_FULL_HOST', nil).presence
OmniAuth.config.full_host = full_host if full_host
