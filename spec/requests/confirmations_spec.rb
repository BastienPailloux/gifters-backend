# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'E-mail confirmation (web)', type: :request do
  before { allow(NewUi).to receive(:enabled?).and_return(true) }

  let!(:user) { create(:user, :unconfirmed, email: 'camille@example.com') }

  it 'confirms the address from the e-mailed link' do
    user.send_confirmation_instructions
    token = ActionMailer::Base.deliveries.last.text_part.body.decoded[/confirmation_token=([\w-]+)/, 1]

    get user_confirmation_path(confirmation_token: token)

    expect(user.reload).to be_confirmed
    expect(response).to redirect_to(new_user_session_path)
    expect(flash[:notice]).to eq('Ton adresse e-mail est confirmée.')
  end

  it 'refuses an invalid token' do
    get user_confirmation_path(confirmation_token: 'forged')

    expect(user.reload).not_to be_confirmed
    expect(response.parsed_body.at_css('[role="alert"]')).to be_present
    expect(response.parsed_body.at_css('form')['action']).to eq('/confirmation')
  end

  it 'resends the instructions with a neutral answer' do
    post user_confirmation_path, params: { user: { email: 'camille@example.com' } }

    expect(response).to redirect_to(new_user_session_path)
    expect(ActionMailer::Base.deliveries.last.to).to eq(['camille@example.com'])
  end

  it 'answers the same neutral way without any e-mail parameter' do
    ActionMailer::Base.deliveries.clear

    post user_confirmation_path

    expect(response).to redirect_to(new_user_session_path)
    expect(ActionMailer::Base.deliveries).to be_empty
  end

  it 'is not exposed under the JSON API' do
    expect(Rails.application.routes.url_helpers).not_to respond_to(:api_v1_user_confirmation_path)
  end
end
