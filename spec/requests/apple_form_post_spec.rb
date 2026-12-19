# frozen_string_literal: true

require 'rails_helper'

# Apple POSTs back cross-site, without the SameSite=Lax session cookie:
# OmniauthGate re-submits the fields from our origin first.
RSpec.describe 'Sign in with Apple form_post return', type: :request do
  before { allow(NewUi).to receive(:enabled?).and_return(true) }

  it 'answers the cross-site POST with a page re-submitting the same fields' do
    post '/auth/apple/callback', params: { code: 'c0de', state: 'st"ate', user: '{"name":{"firstName":"Léa"}}' }

    expect(response).to have_http_status(:ok)
    expect(response.headers['Cache-Control']).to include('no-store')
    form = response.parsed_body.at_css('form#apple-callback')
    expect(form['method']).to eq('post')
    expect(form['action']).to eq('/auth/apple/callback')
    fields = form.css('input[type=hidden]').to_h { |input| [input['name'], input['value']] }
    expect(fields).to eq('code' => 'c0de', 'state' => 'st"ate', 'user' => '{"name":{"firstName":"Léa"}}',
                         '_bounced' => '1')
  end

  it 'lets the re-submitted POST reach the callback' do
    mock_omniauth(:apple, uid: 'apple-uid', email: 'lea@example.com', name: 'Léa')

    post '/auth/apple/callback', params: { code: 'c0de', _bounced: '1' }

    expect(response).to redirect_to(dashboard_path)
    expect(User.find_by(email: 'lea@example.com').identities.pluck(:provider)).to eq(['apple'])
  end

  it 'answers 404 under /auth while NEW_UI is disabled' do
    allow(NewUi).to receive(:enabled?).and_return(false)

    post '/auth/apple/callback', params: { code: 'c0de' }

    expect(response).to have_http_status(:not_found)
  end
end
