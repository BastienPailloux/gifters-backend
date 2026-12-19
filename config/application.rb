require_relative "boot"

require "rails/all"

# Require the gems listed in Gemfile, including any gems
# you've limited to :test, :development, or :production.
Bundler.require(*Rails.groups)

module Gifters
  class Application < Rails::Application
    # Initialize configuration defaults for originally generated Rails version.
    config.load_defaults 7.1

    # Configuration pour les locales disponibles
    config.i18n.available_locales = [:en, :fr]
    config.i18n.default_locale = :en

    # Please, add to the `ignore` list any other `lib` subdirectories that do
    # not contain `.rb` files, or that should not be reloaded or eager loaded.
    # Common ones are `templates`, `generators`, or `middleware`, for example.
    config.autoload_lib(ignore: %w(assets tasks))

    # In front of the OmniAuth strategies that Devise appends (see lib/omniauth_gate.rb).
    require_relative '../lib/new_ui'
    require_relative '../lib/web_origin'
    require_relative '../lib/omniauth_gate'
    config.middleware.use OmniauthGate

    # Configuration for the application, engines, and railties goes here.
    #
    # These settings can be overridden in specific environments using the files
    # in config/environments, which are processed later.
    #
    # config.time_zone = "Central Time (US & Canada)"
    # config.eager_load_paths << Rails.root.join("extras")

    # Full-stack app: HTML views (Hotwire) are served alongside the JSON API
    # under /api/v1. Session, cookies and flash middlewares are included by
    # default; API controllers inherit from ActionController::API and stay
    # stateless (JWT), HTML controllers inherit from ApplicationController.

    # Permettre à ActionController::API d'accéder aux méthodes de Devise
    config.to_prepare do
      ActionController::API.send :include, ActionController::Cookies
      ActionController::API.send :include, ActionController::HttpAuthentication::Basic::ControllerMethods
      ActionController::API.send :include, ActionController::HttpAuthentication::Token::ControllerMethods
    end
  end
end
