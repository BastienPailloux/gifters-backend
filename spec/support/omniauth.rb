# frozen_string_literal: true

# Google and Apple are never called in tests: OmniAuth answers the request
# phase with the mock below and redirects straight to the callback.
module OmniauthHelpers
  DEFAULT_INFO = { email: 'camille@example.com', email_verified: true, name: 'Camille Martin',
                   first_name: 'Camille', last_name: 'Martin' }.freeze

  def mock_omniauth(provider, uid: '123456', **info)
    OmniAuth.config.mock_auth[provider] = OmniAuth::AuthHash.new(
      provider: provider.to_s, uid: uid, info: DEFAULT_INFO.merge(info)
    )
  end

  # The provider refused or the user cancelled ("access_denied").
  def mock_omniauth_failure(provider, reason = :access_denied)
    OmniAuth.config.mock_auth[provider] = reason
  end
end

RSpec.configure do |config|
  config.include OmniauthHelpers

  config.before do
    OmniAuth.config.test_mode = true
  end

  config.after do
    OmniAuth.config.mock_auth.except!(:google_oauth2, :apple)
  end
end
