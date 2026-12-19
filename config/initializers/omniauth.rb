# frozen_string_literal: true

OmniAuth.config.logger = Rails.logger

# Production: callback URLs (redirect_uri sent to Google / Apple) built from
# the web origin (WEB_ORIGIN, see lib/web_origin.rb), not from the Host header.
full_host = WebOrigin.url
OmniAuth.config.full_host = full_host if full_host
