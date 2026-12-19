# frozen_string_literal: true

require 'rails_helper'

# Discussion sur un cadeau (GIF-11) : 404 pour qui ne doit pas la voir, sans révéler qu'elle existe.
RSpec.describe 'Discussion on a gift', type: :request do
  include Devise::Test::IntegrationHelpers

  let(:circle) { create(:group) }
  let(:alice) { create(:user, name: 'Alice') }
  let(:lea) { create(:managed_user, name: 'Léa', parent: alice) }
  let(:bob) { create(:user, name: 'Bob') }
  let(:claire) { create(:user, name: 'Claire') }
  let(:outsider) { create(:user) }
  let(:wish) do
    idea = build(:gift_idea, created_by: alice, recipients: [lea], title: 'Draisienne')
    idea.save!(validate: false)
    idea
  end
  let(:turbo_stream) { { 'Accept' => 'text/vnd.turbo-stream.html, text/html' } }

  before do
    allow(NewUi).to receive(:enabled?).and_return(true)
    [alice, lea, bob, claire].each { |user| create(:membership, user: user, group: circle) }
  end

  it 'requires a session' do
    get gift_idea_comments_path(wish)

    expect(response).to redirect_to(new_user_session_path)
  end

  describe 'GET /cadeaux/:id/discussion' do
    def secret_band
      response.parsed_body.at_css('[role="note"]').text.squish
    end

    it 'shows the gift and its discussion to a member of the circle' do
      wish.comments.create!(user: claire, body: 'Je la commande vendredi.')
      sign_in bob, scope: :user

      get gift_idea_comments_path(wish)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include('Draisienne', 'Discussion', 'Je la commande vendredi.')
    end

    it 'says above the discussion that the managed recipient and her parents do not see it' do
      sign_in bob, scope: :user

      get gift_idea_comments_path(wish)

      expect(secret_band).to eq('Léa et ses parents ne voient pas ce qui suit.')
    end

    it 'names only the recipients themselves when none of them is managed' do
      idea = build(:gift_idea, created_by: bob, recipients: [claire, alice]).tap { |i| i.save!(validate: false) }
      sign_in bob, scope: :user

      get gift_idea_comments_path(idea)

      expect(secret_band).to eq('Alice et Claire ne voient pas ce qui suit.')
    end

    it 'answers 404 to the recipient\'s parent, to someone outside the circle and for an unknown gift' do
      { alice => wish.id, outsider => wish.id, bob => 0 }.each do |user, id|
        sign_in user, scope: :user
        get gift_idea_comments_path(id)
        expect(response).to have_http_status(:not_found)
      end
    end

    it 'answers 404 to the recipient of a wish' do
      sign_in bob, scope: :user
      own_wish = build(:gift_idea, created_by: bob, recipients: [bob]).tap { |idea| idea.save!(validate: false) }

      get gift_idea_comments_path(own_wish)

      expect(response).to have_http_status(:not_found)
    end
  end

  describe 'POST /cadeaux/:id/discussion' do
    it 'adds the message and gives back an empty field' do
      sign_in bob, scope: :user

      expect {
        post gift_idea_comments_path(wish), params: { comment: { body: 'Ok pour moi' } }, headers: turbo_stream
      }.to change(wish.comments, :count).by(1)

      expect(wish.comments.last).to have_attributes(user: bob, body: 'Ok pour moi')
      expect(response.media_type).to eq('text/vnd.turbo-stream.html')
      expect(response.body).to include('action="replace"', Ruban::CommentFormComponent.dom_id_for(wish))
      expect(response.body).not_to include('value="Ok pour moi"')
    end

    it 'redirects back to the discussion without Turbo' do
      sign_in bob, scope: :user

      post gift_idea_comments_path(wish), params: { comment: { body: 'Ok' } }

      expect(response).to redirect_to(gift_idea_comments_path(wish))
    end

    it 'keeps the text and says why when the message is empty' do
      sign_in bob, scope: :user

      expect {
        post gift_idea_comments_path(wish), params: { comment: { body: '  ' } }, headers: turbo_stream
      }.not_to change(Comment, :count)

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include('aria-invalid', 'Message doit être rempli(e)')
    end

    it 'refuses too many messages in a row from the same person, and says so' do
      # The test cache (null_store) counts nothing: pretend the limit is passed.
      allow(CommentsController.cache_store).to receive(:increment).and_return(1000)
      sign_in bob, scope: :user

      expect {
        post gift_idea_comments_path(wish), params: { comment: { body: 'Spam' } }, headers: turbo_stream
      }.not_to change(Comment, :count)

      expect(response).to have_http_status(:too_many_requests)
      expect(response.body).to include(Ruban::CommentFormComponent.dom_id_for(wish), 'Trop de messages')
    end

    it 'shows the page again with the error in the form when too many messages are sent without Turbo' do
      allow(CommentsController.cache_store).to receive(:increment).and_return(1000)
      sign_in bob, scope: :user

      post gift_idea_comments_path(wish), params: { comment: { body: 'Spam' } }

      expect(response).to have_http_status(:too_many_requests)
      form = response.parsed_body.at_css("##{Ruban::CommentFormComponent.dom_id_for(wish)}")
      expect(form.text).to include('Trop de messages')
    end

    it 'answers 404 to the parents of a managed recipient, and writes nothing' do
      sign_in alice, scope: :user

      expect {
        post gift_idea_comments_path(wish), params: { comment: { body: 'Coucou' } }, headers: turbo_stream
      }.not_to change(Comment, :count)

      expect(response).to have_http_status(:not_found)
    end
  end

  describe 'DELETE /cadeaux/:id/discussion/:comment_id' do
    let!(:comment) { wish.comments.create!(user: bob, body: 'Oups') }

    it 'deletes a message of its author' do
      sign_in bob, scope: :user

      expect { delete gift_idea_comment_path(wish, comment), headers: turbo_stream }
        .to change(Comment, :count).by(-1)
      expect(response).to have_http_status(:ok)
    end

    it 'answers 404 to another member, and to the recipient\'s parent' do
      [claire, alice].each do |user|
        sign_in user, scope: :user
        delete gift_idea_comment_path(wish, comment), headers: turbo_stream
        expect(response).to have_http_status(:not_found)
      end
      expect(comment.reload).to be_persisted
    end

    it 'answers 404 for a message of another gift' do
      other = build(:gift_idea, created_by: bob, recipients: [claire]).tap { |idea| idea.save!(validate: false) }
      sign_in bob, scope: :user

      delete gift_idea_comment_path(other, comment), headers: turbo_stream

      expect(response).to have_http_status(:not_found)
      expect(comment.reload).to be_persisted
    end
  end

  it 'is not routed while NEW_UI is off' do
    allow(NewUi).to receive(:enabled?).and_return(false)
    sign_in bob, scope: :user

    get "/cadeaux/#{wish.id}/discussion"

    expect(response).to have_http_status(:not_found)
  end
end
