source "https://rubygems.org"

ruby "3.4.13"

# Bundle edge Rails instead: gem "rails", github: "rails/rails", branch: "main"
gem "rails"

# Use rack-cors for handling Cross-Origin Resource Sharing
gem 'rack-cors'

# The modern asset pipeline for Rails [https://github.com/rails/propshaft]
gem "propshaft"

# Tailwind CSS v4 for the Rails views [https://github.com/rails/tailwindcss-rails]
gem "tailwindcss-rails", "~> 4.0"

# Reusable, testable view components [https://viewcomponent.org]
gem "view_component"

# Database-backed adapters for Active Job and Action Cable (Postgres)
gem "solid_queue"
gem "solid_cable"

# Use postgresql as the database for Active Record
gem "pg", "~> 1.1"

# Use the Puma web server [https://github.com/puma/puma]
gem "puma", ">= 5.0"

# Use JavaScript with ESM import maps [https://github.com/rails/importmap-rails]
gem "importmap-rails"

# Hotwire's SPA-like page accelerator [https://turbo.hotwired.dev]
gem "turbo-rails"

# Hotwire's modest JavaScript framework [https://stimulus.hotwired.dev]
gem "stimulus-rails"

# Build JSON APIs with ease [https://github.com/rails/jbuilder]
gem "jbuilder"

# Use Redis adapter to run Action Cable in production
# gem "redis", ">= 4.0.1"

# Use Kredis to get higher-level data types in Redis [https://github.com/rails/kredis]
# gem "kredis"

# Use Active Model has_secure_password [https://guides.rubyonrails.org/active_model_basics.html#securepassword]
# gem "bcrypt", "~> 3.1.7"

# Windows does not include zoneinfo files, so bundle the tzinfo-data gem
gem "tzinfo-data", platforms: %i[ windows jruby ]

# Reduces boot times through caching; required in config/boot.rb
gem "bootsnap", require: false

# Use Active Storage variants [https://guides.rubyonrails.org/active_storage_overview.html#transforming-images]
# gem "image_processing", "~> 1.2"

# Authentication
gem 'devise'
gem 'devise-jwt'
gem 'jsonapi-serializer'

# Authorization
gem 'pundit'

# Service objects with dry-rb
gem 'dry-transaction'
gem 'dry-monads'
gem 'dry-validation'

# Serialization
gem 'active_model_serializers', '~> 0.10.13'

# HTML parsing
gem 'nokogiri', '~> 1.18'
gem 'open_uri_redirections', '~> 0.2.1' # Support des redirections pour open-uri

# Gem pour l'intégration avec Brevo (anciennement Sendinblue)
gem 'brevo'

group :development, :test do
  # See https://guides.rubyonrails.org/debugging_rails_applications.html#debugging-with-the-debug-gem
  gem "debug", platforms: %i[ mri windows ]
  gem "rspec-rails"
  gem "factory_bot_rails"
  gem "faker"
  gem "database_cleaner-active_record"
  gem "shoulda-matchers"
  gem "simplecov", require: false
  gem 'dotenv-rails'
  gem 'pundit-matchers' # Pour tester les policies Pundit

  # Missing / unused translation keys (spec/i18n_spec.rb and CI)
  gem 'i18n-tasks', '~> 1.2', require: false

  # Gems pour CI/CD
  gem 'rubocop', require: false
  gem 'rubocop-rails', require: false
  gem 'rubocop-rspec', require: false
  gem 'rubocop-performance', require: false
  gem 'brakeman', require: false
  gem 'bundler-audit', require: false
end

group :development do
  # Use console on exceptions pages [https://github.com/rails/web-console]
  gem "web-console"

  # Add speed badges [https://github.com/MiniProfiler/rack-mini-profiler]
  # gem "rack-mini-profiler"

  # Speed up commands on slow machines / big apps [https://github.com/rails/spring]
  # gem "spring"

  # Visualiser les emails en développement
  gem "letter_opener"

  # To optimize Claude Code
  gem 'claude-on-rails'
end

group :test do
  # Use system testing [https://guides.rubyonrails.org/testing.html#system-testing]
  gem "capybara"
  gem "cuprite"
end

gem "rails-i18n", "~> 8.1"

# Social sign in (web, Ruban): Google and Sign in with Apple via Devise :omniauthable
gem 'omniauth-google-oauth2'
gem 'omniauth-apple'
gem 'omniauth-rails_csrf_protection'

# QR code (SVG) of the invitation link of a circle (GIF-13)
gem 'rqrcode', '~> 3.1'
