# frozen_string_literal: true

require 'capybara/cuprite'

# System specs run in headless Chrome driven over CDP (Cuprite), no chromedriver needed.
Capybara.register_driver(:cuprite) do |app|
  Capybara::Cuprite::Driver.new(
    app,
    window_size: [1400, 1000],
    headless: ENV['HEADLESS'] != 'false',
    process_timeout: 20,
    timeout: 10,
    # CI containers often lack a usable sandbox / large /dev/shm.
    browser_options: ENV['CI'] ? { 'no-sandbox' => nil, 'disable-dev-shm-usage' => nil } : {}
  )
end

RSpec.configure do |config|
  config.before(:each, type: :system) do
    driven_by :cuprite
  end
end
