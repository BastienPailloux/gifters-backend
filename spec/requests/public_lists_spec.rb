# frozen_string_literal: true

require 'rails_helper'

# Page publique d'une liste partagée par lien, sans compte (GIF-14), derrière NEW_UI.
RSpec.describe 'Public wish list', type: :request do
  before { allow(NewUi).to receive(:enabled?).and_return(true) }

  let(:owner) { create(:user, name: 'Mamie') }
  let(:stranger) { create(:user) }
  let!(:link) { create(:list_share_link, owner: owner) }

  def sign_in_as(user)
    post user_session_path, params: { user: { email: user.email, password: 'password' } }
  end

  describe 'GET /l/:token' do
    it 'shows the owner and the available wishes, hides the rest, and is not indexable' do
      create(:gift_idea, title: 'Foulard bleu', created_by: owner, recipients: [owner])
      create(:gift_idea, title: 'Idée secrète', created_by: stranger, recipients: [owner])
      create(:gift_idea, title: 'Déjà pris', created_by: owner, recipients: [owner],
                         status: 'reserved', buyer: stranger)

      get public_list_path(link.token)

      expect(response).to have_http_status(:ok)
      expect(response.headers['X-Robots-Tag']).to eq('noindex, nofollow')
      expect(response.body).to include('name="robots" content="noindex, nofollow"')
      expect(response.body).to include('Mamie', 'Foulard bleu')
      expect(response.body).not_to include('Idée secrète', 'Déjà pris')
    end

    it 'shows no name nor e-mail field to a signed-in member' do
      create(:gift_idea, created_by: owner, recipients: [owner])
      sign_in_as(stranger)

      get public_list_path(link.token)

      expect(response.parsed_body.css('input[name="name"], input[name="email"]')).to be_empty
    end

    it 'prefills the name, not required, for a returning guest' do
      wish = create(:gift_idea, created_by: owner, recipients: [owner])
      other = create(:gift_idea, created_by: owner, recipients: [owner])
      post public_list_reservations_path(link.token), params: { gift_idea_id: wish.id, name: 'Paul' }

      get public_list_path(link.token)

      field = response.parsed_body.at_css("form input[name='name']")
      expect(field['value']).to eq('Paul')
      expect(field['required']).to be_nil
      expect(other.reload.status).to eq('available')
    end

    it 'requires the name from a first-time visitor' do
      create(:gift_idea, created_by: owner, recipients: [owner])

      get public_list_path(link.token)

      expect(response.parsed_body.at_css("input[name='name']")['required']).not_to be_nil
    end

    it 'mentions neither discussion nor participation' do
      wish = create(:gift_idea, created_by: owner, recipients: [owner])

      get public_list_path(link.token)

      expect(response.body).not_to include(gift_idea_comments_path(wish))
      expect(response.body).not_to include('/cadeaux/')
      expect(response.parsed_body.at('body').text).not_to match(/discussion|participer/i)
    end

    it 'answers 404 (still not indexable) for a revoked token' do
      link.revoke!

      get public_list_path(link.token)

      expect(response).to have_http_status(:not_found)
      expect(response.body).to include(I18n.t('list_shares.not_found', locale: :fr))
      expect(response.headers['X-Robots-Tag']).to eq('noindex, nofollow')
    end

    it 'answers 404 for an unknown token' do
      get public_list_path('nope')

      expect(response).to have_http_status(:not_found)
      expect(response.body).to include(I18n.t('list_shares.not_found', locale: :fr))
    end

    it 'redirects the signed-in owner to the dashboard' do
      sign_in_as(owner)

      get public_list_path(link.token)

      expect(response).to redirect_to(dashboard_path)
    end

    it 'redirects the parent of a managed owner to the dashboard' do
      parent = create(:user)
      child = create(:managed_user, parent: parent)
      child_link = create(:list_share_link, owner: child, created_by: parent)
      sign_in_as(parent)

      get public_list_path(child_link.token)

      expect(response).to redirect_to(dashboard_path)
    end

    it 'shows the page to another signed-in user' do
      sign_in_as(stranger)

      get public_list_path(link.token)

      expect(response).to have_http_status(:ok)
    end
  end

  describe 'rate limit' do
    before { allow(PublicListsController.cache_store).to receive(:increment).and_return(1000) }

    it 'answers 429 past the limit, unknown tokens included' do
      get public_list_path(link.token)
      expect(response).to have_http_status(:too_many_requests)

      get public_list_path('nope')
      expect(response).to have_http_status(:too_many_requests)
    end
  end
end
