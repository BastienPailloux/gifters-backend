# frozen_string_literal: true

require 'rails_helper'

# Créer / régénérer / désactiver le lien de partage de sa liste (GIF-14), derrière NEW_UI.
RSpec.describe 'List share links', type: :request do
  before { allow(NewUi).to receive(:enabled?).and_return(true) }

  let(:claire) { create(:user, name: 'Claire') }

  def sign_in_as(user)
    post user_session_path, params: { user: { email: user.email, password: 'password' } }
  end

  def t_fr(key) = I18n.t(key, locale: :fr)

  describe 'POST /partage-de-liste' do
    it 'redirects to the sign in page when signed out' do
      expect { post list_share_link_path }.not_to change(ListShareLink, :count)

      expect(response).to redirect_to(new_user_session_path)
    end

    it 'creates the link of the signed in user' do
      sign_in_as(claire)

      expect { post list_share_link_path }.to change { claire.list_share_links.active.count }.from(0).to(1)

      expect(response).to redirect_to(dashboard_path)
      expect(flash[:notice]).to eq(t_fr('list_share_links.create.created'))
      expect(claire.list_share_link.created_by).to eq(claire)
    end

    it 'says the previous link stops working only when one was active' do
      create(:list_share_link, owner: claire)
      sign_in_as(claire)

      post list_share_link_path

      expect(flash[:notice]).to eq(t_fr('list_share_links.create.regenerated'))
    end

    it 'regenerates: the previous token stops working' do
      old = create(:list_share_link, owner: claire)
      sign_in_as(claire)

      post list_share_link_path

      fresh = claire.reload.list_share_link
      expect(fresh.token).not_to eq(old.token)
      expect(old.reload).not_to be_active
      delete destroy_user_session_path
      get public_list_path(old.token)
      expect(response).to have_http_status(:not_found)
      get public_list_path(fresh.token)
      expect(response).to have_http_status(:ok)
    end

    it 'lets a parent create the link of a managed profile' do
      child = create(:managed_user, parent: claire)
      sign_in_as(claire)

      post list_share_link_path, params: { owner_id: child.id }

      expect(response).to redirect_to(dashboard_path)
      expect(child.reload.list_share_link.created_by).to eq(claire)
    end

    it 'answers 404 for the profile of someone else' do
      other = create(:user)
      sign_in_as(claire)

      expect { post list_share_link_path, params: { owner_id: other.id } }.not_to change(ListShareLink, :count)

      expect(response).to have_http_status(:not_found)
    end
  end

  describe 'DELETE /partage-de-liste' do
    it 'redirects to the sign in page when signed out' do
      link = create(:list_share_link, owner: claire)

      delete list_share_link_path

      expect(response).to redirect_to(new_user_session_path)
      expect(link.reload).to be_active
    end

    it 'disables the link' do
      link = create(:list_share_link, owner: claire)
      sign_in_as(claire)

      delete list_share_link_path

      expect(response).to redirect_to(dashboard_path)
      expect(flash[:notice]).to eq(t_fr('list_share_links.destroy.revoked'))
      expect(link.reload).not_to be_active
    end

    it 'disables the link of a managed profile for its parent' do
      child = create(:managed_user, parent: claire)
      link = create(:list_share_link, owner: child, created_by: claire)
      sign_in_as(claire)

      delete list_share_link_path, params: { owner_id: child.id }

      expect(link.reload).not_to be_active
    end

    it 'answers 404 and keeps the link when the owner is not manageable' do
      other = create(:user)
      link = create(:list_share_link, owner: other)
      sign_in_as(claire)

      delete list_share_link_path, params: { owner_id: other.id }

      expect(response).to have_http_status(:not_found)
      expect(link.reload).to be_active
    end
  end

  describe 'on the dashboard' do
    it 'shows the link of the user and of each managed profile' do
      child = create(:managed_user, name: 'Léo', parent: claire)
      link = create(:list_share_link, owner: claire)
      sign_in_as(claire)

      get dashboard_path

      expect(response.body).to include(public_list_url(link.token))
      expect(response.body).to include('Léo')
      expect(child.list_share_link).to be_nil
    end

    it 'builds the shared URL on the web origin (WEB_ORIGIN), not the request host' do
      allow(WebOrigin).to receive(:url_options).and_return(host: 'gifters.fr', protocol: 'https')
      link = create(:list_share_link, owner: claire)
      sign_in_as(claire)

      get dashboard_path

      expect(response.body).to include("https://gifters.fr/l/#{link.token}")
    end
  end
end
