# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Sign in by magic link', type: :request do
  include ActiveJob::TestHelper

  before { allow(NewUi).to receive(:enabled?).and_return(true) }

  let!(:user) { create(:user, name: 'Camille', email: 'camille@example.com') }

  def request_link(email = 'camille@example.com')
    perform_enqueued_jobs { post magic_links_path, params: { email: email } }
  end

  def link_token
    mail = ActionMailer::Base.deliveries.last
    mail.html_part.body.decoded[%r{/lien-magique/([\w-]+)}, 1]
  end

  def signed_in?
    get dashboard_path
    response.ok?
  end

  it 'serves the request form' do
    get new_magic_link_path

    expect(response).to have_http_status(:ok)
    expect(response.body).to include('Reçois un lien magique')
  end

  describe 'POST /lien-magique' do
    it 'e-mails a link to the account and redirects with a neutral message' do
      request_link('  Camille@Example.com ')

      expect(response).to redirect_to(new_user_session_path)
      expect(flash[:notice]).to include('Si un compte existe pour cette adresse')
      expect(ActionMailer::Base.deliveries.map(&:to)).to eq([['camille@example.com']])
      expect(link_token).to be_present
    end

    it 'looks the account up in a job, not in the request (same response time either way)' do
      expect { post magic_links_path, params: { email: 'camille@example.com' } }
        .to have_enqueued_job(MagicLinkRequestJob).with('camille@example.com')
      expect { post magic_links_path, params: { email: 'nobody@example.com' } }
        .to have_enqueued_job(MagicLinkRequestJob).with('nobody@example.com')
      expect(MagicLinkToken.count).to eq(0)
    end

    it 'gives the same answer without sending anything for an unknown e-mail' do
      request_link('nobody@example.com')

      expect(response).to redirect_to(new_user_session_path)
      expect(flash[:notice]).to include('Si un compte existe pour cette adresse')
      expect(ActionMailer::Base.deliveries).to be_empty
      expect(MagicLinkToken.count).to eq(0)
    end

    it 'sends nothing to a managed profile' do
      create(:managed_user, email: 'lea@example.com')

      request_link('lea@example.com')

      expect(ActionMailer::Base.deliveries).to be_empty
    end
  end

  describe 'following the link' do
    it 'shows a confirmation page without consuming the link (mail scanners prefetch GET)' do
      request_link

      get magic_link_path(link_token)
      get magic_link_path(link_token)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include('camille@example.com')
      expect(MagicLinkToken.last.used_at).to be_nil
      expect(signed_in?).to be(false)
    end

    it 'signs in, remembered, with the button and redirects to the dashboard' do
      request_link

      post consume_magic_link_path(link_token)

      expect(response).to redirect_to(dashboard_path)
      expect(cookies['remember_user_token']).to be_present
      expect(signed_in?).to be(true)
    end

    it 'confirms the address of the account and signs out whoever set its password before' do
      user.update_columns(confirmed_at: nil) # rubocop:disable Rails/SkipsModelValidations
      squatter = open_session
      squatter.post user_session_path, params: { user: { email: 'camille@example.com', password: 'password' } }
      request_link

      post consume_magic_link_path(link_token)

      expect(user.reload).to be_confirmed
      expect(flash[:notice]).to include('ajoute un nouveau mot de passe')
      expect(squatter.get(dashboard_path)).to eq(302)
      expect(squatter.response.location).to end_with(new_user_session_path)
    end

    it 'refuses a link already used' do
      request_link
      token = link_token
      post consume_magic_link_path(token)
      delete destroy_user_session_path

      post consume_magic_link_path(token)

      expect(response).to redirect_to(new_magic_link_path)
      expect(flash[:alert]).to include('a expiré ou a déjà servi')
      expect(signed_in?).to be(false)
    end

    it 'refuses an expired link (15 minutes)' do
      request_link
      token = link_token

      travel 16.minutes do
        get magic_link_path(token)
        expect(response).to redirect_to(new_magic_link_path)

        post consume_magic_link_path(token)
        expect(response).to redirect_to(new_magic_link_path)
        expect(flash[:alert]).to include('a expiré ou a déjà servi')
        expect(signed_in?).to be(false)
      end
    end

    it 'refuses a forged link' do
      post consume_magic_link_path('forged-token')

      expect(response).to redirect_to(new_magic_link_path)
      expect(signed_in?).to be(false)
    end
  end

  context 'when NEW_UI is disabled' do
    before { allow(NewUi).to receive(:enabled?).and_return(false) }

    it 'is not routed' do
      get '/lien-magique'

      expect(response).to have_http_status(:not_found)
    end
  end
end
