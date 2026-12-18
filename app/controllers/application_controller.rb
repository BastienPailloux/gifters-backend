# frozen_string_literal: true

# Base controller for the HTML (Hotwire) part of the app: session, cookies,
# flash and CSRF protection. The JSON API under /api/v1 inherits from
# Api::V1::BaseController (ActionController::API, stateless JWT) instead.
class ApplicationController < ActionController::Base
  protect_from_forgery with: :exception
end
