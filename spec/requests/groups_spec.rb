# frozen_string_literal: true

require 'rails_helper'

# Page cercle provisoire (l'écran complet arrive avec GIF-23) et son lien d'invitation (GIF-13).
RSpec.describe 'Circle page and its invitation link', type: :request do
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

  describe 'GET /cercles/:id' do
    it 'shows an admin the circle, its members, the short link and its QR code' do
      sign_in_as(claire)

      get group_path(group)

      expect(response).to have_http_status(:ok)
      body = response.body
      expect(body).to include('Famille Pailloux', 'Claire', 'Marc')
      expect(body).to include('/i/k7p2-mx')
      expect(body).to include('<svg').and include('QR code')
      expect(body).to include('Régénérer le lien', 'Désactiver le lien')
    end

    it 'shows a member the circle without the invitation link' do
      sign_in_as(marc)

      get group_path(group)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include('Famille Pailloux')
      expect(response.body).not_to include('k7p2-mx')
    end

    it 'answers 404 to someone outside the circle' do
      sign_in_as(create(:user))

      get group_path(group)

      expect(response).to have_http_status(:not_found)
    end

    it 'asks a visitor to sign in' do
      get group_path(group)

      expect(response).to redirect_to(new_user_session_path)
    end

    it 'offers to create a link when none is active' do
      invitation.revoke!
      sign_in_as(claire)

      get group_path(group)

      expect(response.body).to include('Créer un lien')
      expect(response.body).not_to include('k7p2-mx')
    end
  end

  describe 'POST /cercles/:id/invitation (regenerate)' do
    it 'replaces the link: the previous one stops working' do
      sign_in_as(claire)

      post group_invitation_link_path(group)

      expect(response).to redirect_to(group_path(group))
      expect(invitation.reload).to be_revoked
      expect(group.invitation_link).to be_active.and have_attributes(created_by: claire)
    end

    it 'is refused to a simple member' do
      sign_in_as(marc)

      post group_invitation_link_path(group)

      expect(response).to have_http_status(:not_found)
      expect(invitation.reload).to be_active
    end
  end

  describe 'DELETE /cercles/:id/invitation (revoke)' do
    it 'disables the link' do
      sign_in_as(claire)

      delete group_invitation_link_path(group)

      expect(response).to redirect_to(group_path(group))
      expect(invitation.reload).to be_revoked
      expect(group.invitation_link).to be_nil
    end
  end

  describe 'POST /cercles/:id/invitation/email' do
    include ActiveJob::TestHelper

    it 'e-mails the short link of the circle' do
      sign_in_as(claire)

      perform_enqueued_jobs do
        post email_group_invitation_link_path(group), params: { email: 'paul@example.com' }
      end

      expect(response).to redirect_to(group_path(group))
      mail = ActionMailer::Base.deliveries.find { |m| m.to == ['paul@example.com'] }
      expect(mail.html_part.body.decoded).to include('/i/k7p2-mx')
    end

    it 'is sent in the name of the admin who sends it, not of the author of the link' do
      sylvie = create(:user, name: 'Sylvie')
      group.add_user(sylvie, 'admin')
      sign_in_as(sylvie)

      perform_enqueued_jobs do
        post email_group_invitation_link_path(group), params: { email: 'paul@example.com' }
      end

      expect(ActionMailer::Base.deliveries.last.subject).to start_with('Sylvie ')
    end

    it 'refuses an invalid address' do
      sign_in_as(claire)

      post email_group_invitation_link_path(group), params: { email: 'nope' }

      expect(response).to redirect_to(group_path(group))
      expect(flash[:alert]).to be_present
      expect(enqueued_jobs).to be_empty
    end
  end
end
