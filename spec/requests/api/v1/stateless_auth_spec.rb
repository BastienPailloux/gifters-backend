# frozen_string_literal: true

require 'rails_helper'

# The JSON API is stateless: it authenticates with the JWT of the Authorization
# header only. A session cookie must never authenticate an API request, since
# API controllers have no CSRF protection.
RSpec.describe 'API stateless authentication', type: :request do
  include Warden::Test::Helpers

  after { Warden.test_reset! }

  let!(:user) { create(:user, email: 'stateless@example.com', password: 'password123') }

  def login
    post '/api/v1/login', params: { user: { email: user.email, password: 'password123' } }
    expect(response).to have_http_status(:ok)
    response.parsed_body.dig('data', 'token')
  end

  it 'returns a JWT on login' do
    expect(login).to be_present
  end

  it 'does not authenticate API requests with the session cookie alone' do
    login

    get '/api/v1/users/shared_users', headers: { 'Accept' => 'application/json' }

    expect(response).to have_http_status(:unauthorized)
  end

  it 'does not authenticate API requests with a browser (HTML UI) session' do
    # Simulates a session signed in by the HTML UI (Devise scope :user).
    login_as(user, scope: :user)

    get '/api/v1/users/shared_users', headers: { 'Accept' => 'application/json' }

    expect(response).to have_http_status(:unauthorized)
  end

  it 'does not fall back to the browser session when the Authorization header is invalid' do
    login_as(user, scope: :user)

    get '/api/v1/users/shared_users',
        headers: { 'Accept' => 'application/json', 'Authorization' => 'Bearer invalid.token.value' }

    expect(response).to have_http_status(:unauthorized)
  end

  it 'rejects a revoked JWT even with a browser session' do
    token = login
    delete '/api/v1/logout', headers: { 'Authorization' => "Bearer #{token}" }
    login_as(user, scope: :user)

    get '/api/v1/users/shared_users',
        headers: { 'Accept' => 'application/json', 'Authorization' => "Bearer #{token}" }

    expect(response).to have_http_status(:unauthorized)
  end

  it 'authenticates API requests with the JWT returned on login' do
    token = login

    get '/api/v1/users/shared_users',
        headers: { 'Accept' => 'application/json', 'Authorization' => "Bearer #{token}" }

    expect(response).to have_http_status(:ok)
  end
end
