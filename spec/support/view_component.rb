# frozen_string_literal: true

require 'view_component/test_helpers'
require 'capybara/rspec'

RSpec.configure do |config|
  config.include ViewComponent::TestHelpers, type: :component
  config.include Capybara::RSpecMatchers, type: :component
end

# `locale: :fr` on an example group renders its components in that locale.
RSpec.configure do |config|
  config.around(:each, :locale) do |example|
    I18n.with_locale(example.metadata[:locale]) { example.run }
  end
end
