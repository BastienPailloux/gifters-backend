# frozen_string_literal: true

require 'rails_helper'

# Lien court d'invitation gifters.fr/i/<code> et page Bienvenue (GIF-13), derrière NEW_UI.
RSpec.describe 'Invitation short link', type: :request do
  include ActiveJob::TestHelper

  before { allow(NewUi).to receive(:enabled?).and_return(true) }

  let(:claire) { create(:user, name: 'Claire') }
  let(:marc) { create(:user, name: 'Marc') }
  let(:group) do
    create(:group, name: 'Famille Pailloux').tap do |g|
      g.add_user(claire, 'admin')
      g.add_user(marc)
    end
  end
  let!(:invitation) { create(:invitation, group: group, created_by: claire, code: 'k7p2-mx') }

  def sign_in_as(user)
    post user_session_path, params: { user: { email: user.email, password: 'password' } }
  end

  describe 'GET /i/:code' do
    it 'welcomes a visitor: who invites, the circle, its members, then the ways to sign up' do
      get '/i/k7p2-mx'

      expect(response).to have_http_status(:ok)
      body = response.body
      expect(body).to include('Claire t’invite dans')
      expect(body).to include('Famille Pailloux')
      expect(body).to include('Marc')
      expect(body).to include('valable 7 jours')
      expect(body).to include('Rejoindre avec Apple', 'Rejoindre avec Google', 'Recevoir un lien par e-mail')
      expect(body).to include(new_user_session_path)
    end

    it 'names the inviter first among the members' do
      group.add_user(create(:user, name: 'Alice'))

      get '/i/k7p2-mx'

      expect(response.body).to include('Claire, Alice et Marc sont déjà dans le cercle.')
    end

    it 'understands the code typed in capitals and without the dash' do
      get '/i/K7P2MX'

      expect(response).to have_http_status(:ok)
      expect(response.body).to include('Famille Pailloux')
    end

    # Short codes are far easier to guess than the 22 characters of the historical token:
    # an admin invitation of the API must never be reachable by them.
    it 'answers 404 for the code of an admin invitation, and never makes anyone admin' do
      admin_invitation = create(:invitation, :admin, group: group, created_by: claire)
      paul = create(:user, name: 'Paul')

      get "/i/#{admin_invitation.code}"
      expect(response).to have_http_status(:not_found)

      sign_in_as(paul)
      post "/i/#{admin_invitation.code}"
      expect(response).to have_http_status(:not_found)
      expect(group.memberships.find_by(user: paul)).to be_nil
    end

    it 'answers 404 for an unknown code' do
      get '/i/zzzz-zz'

      expect(response).to have_http_status(:not_found)
    end

    it 'offers a signed in visitor to join in one click' do
      sign_in_as(create(:user, name: 'Paul'))

      get '/i/k7p2-mx'

      expect(response.body).to include('Rejoindre le cercle')
      expect(response.body).not_to include('Rejoindre avec Google')
    end

    it 'sends a member straight to the circle' do
      sign_in_as(marc)

      get '/i/k7p2-mx'

      expect(response).to redirect_to(group_path(group))
    end

    context 'when the link expired or was revoked' do
      it 'says so clearly and offers to ask for a new link, without showing the members' do
        invitation.update!(expires_at: 1.minute.ago)

        get '/i/k7p2-mx'

        expect(response).to have_http_status(:gone)
        expect(response.body).to include('Ce lien a expiré')
        expect(response.body).to include('Demander un nouveau lien à Claire')
        expect(response.body).not_to include('Marc')
      end

      it 'treats a revoked link the same way' do
        invitation.revoke!

        get '/i/k7p2-mx'

        expect(response).to have_http_status(:gone)
        expect(response.body).to include('Ce lien a expiré')
      end
    end
  end

  describe 'POST /i/:code (join in one click)' do
    let(:paul) { create(:user, name: 'Paul') }

    it 'adds the signed in user to the circle and opens it' do
      sign_in_as(paul)

      expect { post '/i/k7p2-mx' }.to change { group.users.reload.include?(paul) }.to(true)

      expect(response).to redirect_to(group_path(group))
      expect(flash[:notice]).to start_with('Bienvenue dans').and include('Famille Pailloux')
    end

    it 'does not welcome a member as a newcomer' do
      sign_in_as(marc)

      post '/i/k7p2-mx'

      expect(response).to redirect_to(group_path(group))
      expect(flash[:notice]).to include('Tu fais déjà partie')
    end

    it 'asks a visitor to sign in first' do
      post '/i/k7p2-mx'

      expect(response).to redirect_to(new_user_session_path)
    end

    it 'refuses an expired link' do
      sign_in_as(paul)
      invitation.update!(expires_at: 1.minute.ago)

      post '/i/k7p2-mx'

      expect(response).to redirect_to(short_invitation_path('k7p2-mx'))
      expect(group.users.reload).not_to include(paul)
    end
  end

  describe 'joining after signing up or in from the welcome page' do
    it 'brings an existing account back to the welcome page to confirm, without joining by itself' do
      paul = create(:user, name: 'Paul', email: 'paul@example.com')
      get '/i/k7p2-mx'

      sign_in_as(paul)

      expect(response).to redirect_to(short_invitation_path('k7p2-mx'))
      expect(group.users.reload).not_to include(paul)
      follow_redirect!
      expect(response.body).to include('Rejoindre le cercle')
    end

    it 'does not join an account created otherwise after the visit, signing in by password' do
      get '/i/k7p2-mx'
      paul = travel(1.second) { create(:user, email: 'paul@example.com') }

      sign_in_as(paul)

      expect(response).to redirect_to(short_invitation_path('k7p2-mx'))
      expect(group.users.reload).not_to include(paul)
    end

    it 'forgets an invitation opened more than an hour before signing up' do
      get '/i/k7p2-mx'

      travel 61.minutes do
        post user_registration_path, params: { user: { name: 'Paul', email: 'paul@example.com',
                                                       password: 'secret123', password_confirmation: 'secret123' } }
      end

      expect(response).to redirect_to(dashboard_path)
      expect(group.users.reload.map(&:email)).not_to include('paul@example.com')
    end

    it 'does not join an existing account signing in with Google' do
      get '/i/k7p2-mx'
      paul = travel(1.second) { create(:user, email: 'paul@example.com') }
      mock_omniauth(:google_oauth2, email: 'paul@example.com', name: 'Paul')

      post '/auth/google_oauth2'
      follow_redirect!

      expect(response).to redirect_to(short_invitation_path('k7p2-mx'))
      expect(group.users.reload).not_to include(paul)
    end

    it 'joins after a sign up by e-mail and password' do
      get '/i/k7p2-mx'

      post user_registration_path, params: { user: { name: 'Paul', email: 'paul@example.com', password: 'secret123',
                                                     password_confirmation: 'secret123' } }

      expect(response).to redirect_to(group_path(group))
      expect(group.users.reload.map(&:email)).to include('paul@example.com')
    end

    it 'joins after a sign up through Google' do
      mock_omniauth(:google_oauth2, email: 'paul@example.com', name: 'Paul')
      get '/i/k7p2-mx'

      post '/auth/google_oauth2'
      follow_redirect!

      expect(response).to redirect_to(group_path(group))
      expect(group.users.reload.map(&:email)).to include('paul@example.com')
    end

    it 'does not join when the link expired in between' do
      get '/i/k7p2-mx'
      invitation.update!(expires_at: 1.minute.ago)

      post user_registration_path, params: { user: { name: 'Paul', email: 'paul@example.com', password: 'secret123',
                                                     password_confirmation: 'secret123' } }

      expect(response).to redirect_to(dashboard_path)
      expect(group.users.reload.map(&:email)).not_to include('paul@example.com')
    end

    it 'joins once only (the pending invitation is forgotten)' do
      get '/i/k7p2-mx'
      post user_registration_path, params: { user: { name: 'Paul', email: 'paul@example.com', password: 'password',
                                                     password_confirmation: 'password' } }
      paul = User.find_by!(email: 'paul@example.com')
      group.memberships.find_by(user: paul).destroy
      delete destroy_user_session_path

      sign_in_as(paul)

      expect(response).to redirect_to(dashboard_path)
    end
  end

  describe 'magic link from the welcome page' do
    def request_link(email)
      perform_enqueued_jobs { post magic_links_path, params: { email: email, invitation: 'k7p2-mx' } }
    end

    def link_token
      ActionMailer::Base.deliveries.last.html_part.body.decoded[%r{/lien-magique/([\w-]+)}, 1]
    end

    it 'answers on the welcome page with the neutral message' do
      request_link('paul@example.com')

      expect(response).to redirect_to(short_invitation_path('k7p2-mx'))
      expect(flash[:notice]).to include('Regarde ta boîte mail')
    end

    it 'creates the account of an unknown address, with its name, then joins the circle' do
      request_link('paul@example.com')
      token = link_token

      get magic_link_path(token)
      expect(response.body).to include('Ton prénom')

      post consume_magic_link_path(token), params: { name: 'Paul' }

      paul = User.find_by!(email: 'paul@example.com')
      expect(paul).to have_attributes(name: 'Paul', password?: false)
      expect(response).to redirect_to(group_path(group))
      expect(group.users.reload).to include(paul)
    end

    it 'asks the name again when it is missing' do
      request_link('paul@example.com')

      post consume_magic_link_path(link_token), params: { name: '' }

      expect(response).to have_http_status(:unprocessable_content)
      expect(User.where(email: 'paul@example.com')).to be_empty
    end

    it 'joins from another browser: the invitation travels with the sign up link' do
      request_link('paul@example.com')
      token = link_token
      reset! # another browser, without the session of the welcome page

      post consume_magic_link_path(token), params: { name: 'Paul' }

      expect(response).to redirect_to(group_path(group))
      expect(group.users.reload.map(&:email)).to include('paul@example.com')
    end

    # Anyone can ask a link for someone else's address with their own code: an existing
    # account must not be pulled into a circle by following its sign in link.
    it 'never makes an existing account join by itself: it confirms on the welcome page' do
      paul = create(:user, email: 'paul@example.com')
      request_link('paul@example.com')
      token = link_token
      reset!

      post consume_magic_link_path(token)

      expect(response).to redirect_to(short_invitation_path('k7p2-mx'))
      expect(group.users.reload).not_to include(paul)
    end
  end

  describe 'POST /i/:code/nouveau-lien (ask for a new link)' do
    before { invitation.update!(expires_at: 1.minute.ago) }

    it 'e-mails the inviter once a day, with the same answer every time' do
      perform_enqueued_jobs do
        post '/i/k7p2-mx/nouveau-lien'
        post '/i/k7p2-mx/nouveau-lien'
      end

      expect(response).to redirect_to(short_invitation_path('k7p2-mx'))
      expect(flash[:notice]).to include('Claire')
      mails = ActionMailer::Base.deliveries.select { |m| m.to == [claire.email] }
      expect(mails.size).to eq(1)
      expect(mails.first.html_part.body.decoded).to include(group_path(group))

      travel 25.hours do
        perform_enqueued_jobs { post '/i/k7p2-mx/nouveau-lien' }
      end
      expect(ActionMailer::Base.deliveries.count { |m| m.to == [claire.email] }).to eq(2)
    end

    it 'does nothing for a link still active' do
      invitation.update!(expires_at: 1.day.from_now)

      perform_enqueued_jobs { post '/i/k7p2-mx/nouveau-lien' }

      expect(response).to redirect_to(short_invitation_path('k7p2-mx'))
      expect(ActionMailer::Base.deliveries).to be_empty
    end
  end

  describe 'rate limit (codes are short)' do
    # The test cache (null_store) counts nothing: pretend the limit is passed.
    before { allow(InvitationsController.cache_store).to receive(:increment).and_return(1000) }

    it 'also counts the unknown codes, on every action' do
      get '/i/zzzz-zz'
      expect(response).to have_http_status(:too_many_requests)

      post '/i/zzzz-zz'
      expect(response).to have_http_status(:too_many_requests)

      post '/i/zzzz-zz/nouveau-lien'
      expect(response).to have_http_status(:too_many_requests)
    end
  end

  context 'when NEW_UI is disabled' do
    before { allow(NewUi).to receive(:enabled?).and_return(false) }

    it 'is not routed' do
      get '/i/k7p2-mx'

      expect(response).to have_http_status(:not_found)
    end
  end
end
