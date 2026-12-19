# frozen_string_literal: true

require 'capybara/cuprite'

# System specs run in headless Chrome driven over CDP (Cuprite), no chromedriver needed.
# Not named :cuprite: Rails `driven_by :cuprite` registers its own driver with default options.
Capybara.register_driver(:headless_chrome_cdp) do |app|
  Capybara::Cuprite::Driver.new(
    app,
    window_size: [1400, 1000],
    headless: ENV['HEADLESS'] != 'false',
    process_timeout: 20,
    timeout: 10,
    # Same Accept-Language on every machine: the UI follows it (LocalePreference).
    # CI containers often lack a usable sandbox / large /dev/shm.
    browser_options: { 'accept-lang' => 'fr-FR,fr' }
                       .merge(ENV['CI'] ? { 'no-sandbox' => nil, 'disable-dev-shm-usage' => nil } : {})
  )
end

RSpec.configure do |config|
  config.before(:each, type: :system) do
    driven_by :headless_chrome_cdp
  end
end
