# frozen_string_literal: true

require 'rails_helper'

# Cadeau à plusieurs via l'API (GIF-10).
RSpec.describe 'Api::V1 cadeau à plusieurs', type: :request do
  let(:circle) { create(:group) }
  let(:alice) { create(:user, name: 'Alice') }
  let(:lea) { create(:managed_user, name: 'Léa', parent: alice) }
  let(:bob) { create(:user, name: 'Bob') }
  let(:claire) { create(:user, name: 'Claire') }
  let(:marc) { create(:user, name: 'Marc') }

  let(:wish) do
    idea = build(:gift_idea, created_by: alice, recipients: [lea], price: 120, group_gift_allowed: true)
    idea.save!(validate: false)
    idea
  end

  before do
    [alice, lea, bob, claire, marc].each { |u| create(:membership, user: u, group: circle) }
  end

  def json
    response.parsed_body
  end

  describe 'POST /api/v1/gift_ideas/:id/group_gift' do
    it 'starts a group gift organized by the current user' do
      post "/api/v1/gift_ideas/#{wish.id}/group_gift", params: { goal: 100, amount: 40 }, headers: auth_headers(claire)

      expect(response).to have_http_status(:created)
      pot = json.dig('giftIdea', 'group_gift')
      expect(pot).to include('goal' => '100.0', 'collected' => '40.0', 'remaining' => '60.0', 'my_share' => '40.0')
      expect(pot['organizer']).to eq('id' => claire.id, 'name' => 'Claire')
      expect(json.dig('giftIdea', 'status')).to eq 'buying'
    end

    it 'uses the price as default goal' do
      post "/api/v1/gift_ideas/#{wish.id}/group_gift", headers: auth_headers(claire)
      expect(json.dig('giftIdea', 'group_gift', 'goal')).to eq '120.0'
    end

    it 'answers 422 to a goal or amount that is not a single value' do
      post "/api/v1/gift_ideas/#{wish.id}/group_gift", params: { goal: [1] }, headers: auth_headers(claire)
      expect(response).to have_http_status(:unprocessable_content)
      expect(wish.reload.status).to eq 'available'
    end

    it 'refuses an initial share above the goal' do
      post "/api/v1/gift_ideas/#{wish.id}/group_gift", params: { amount: 150 }, headers: auth_headers(claire)

      expect(response).to have_http_status(:unprocessable_content)
      expect(json['remaining']).to eq '120.0'
      expect(wish.reload.status).to eq 'available'
    end

    it 'answers 404 to the recipient’s parent, without starting anything' do
      post "/api/v1/gift_ideas/#{wish.id}/group_gift", headers: auth_headers(alice)

      expect(response).to have_http_status(:not_found)
      expect(wish.reload.status).to eq 'available'
    end
  end

  context 'with a group gift of 120 € organized by Claire' do
    before do
      wish.start_group_gift!(claire, amount: 50)
      wish.contribute!(marc, 40)
    end

    describe 'GET /api/v1/gift_ideas/:id' do
      it 'shows the pot: gauge, participants, rest to fund, my share, who owes the organizer' do
        get "/api/v1/gift_ideas/#{wish.id}", headers: auth_headers(marc)

        pot = json.dig('giftIdea', 'group_gift')
        expect(pot).to include('goal' => '120.0', 'collected' => '90.0', 'remaining' => '30.0',
                               'funded' => false, 'my_share' => '40.0',
                               'can_contribute' => true, 'can_complete' => true, 'can_withdraw' => true,
                               'can_manage' => false)
        expect(pot['contributions']).to eq [
          { 'user' => { 'id' => claire.id, 'name' => 'Claire' }, 'amount' => '50.0', 'owes_organizer' => false },
          { 'user' => { 'id' => marc.id, 'name' => 'Marc' }, 'amount' => '40.0', 'owes_organizer' => true }
        ]
      end

      it 'hides the pot from the parent of the managed recipient' do
        get "/api/v1/gift_ideas/#{wish.id}", headers: auth_headers(alice)

        expect(json.dig('giftIdea', 'group_gift')).to be_nil
        expect(json.dig('giftIdea', 'can_start_group_gift')).to be false
      end

      it 'hides the organizer (buyer) from the parent of the managed recipient' do
        get "/api/v1/gift_ideas/#{wish.id}", headers: auth_headers(alice)

        expect(json['giftIdea']).to include('buyer_id' => nil, 'buyer' => nil, 'status' => 'buying')
      end

      it 'does not let the parent find the organizer through the buyer filter' do
        get '/api/v1/gift_ideas', params: { buyer_id: claire.id }, headers: auth_headers(alice)

        expect(json['giftIdeas'].pluck('id')).not_to include(wish.id)
      end

      it 'hides the pot in the list too' do
        get '/api/v1/gift_ideas', headers: auth_headers(alice)

        gift = json['giftIdeas'].find { |g| g['id'] == wish.id }
        expect(gift['group_gift']).to be_nil
      end
    end

    describe 'PUT /api/v1/gift_ideas/:id' do
      it 'refuses that the parent of the managed recipient changes the recipients (would reveal the pot)' do
        put "/api/v1/gift_ideas/#{wish.id}", params: { gift_idea: { recipient_ids: [bob.id] } },
                                             headers: auth_headers(alice)

        expect(response).to have_http_status(:unprocessable_content)
        expect(wish.reload.recipient_ids).to eq [lea.id]
        expect(json['giftIdea']).to be_nil
      end
    end

    describe 'PUT /api/v1/gift_ideas/:id (recipients)' do
      it 'refuses to make the organizer or a participant a recipient of the group gift' do
        [claire, marc].each do |user|
          put "/api/v1/gift_ideas/#{wish.id}", params: { gift_idea: { recipient_ids: [lea.id, user.id] } },
                                               headers: auth_headers(bob.tap { make_creator(bob) })

          expect(response).to have_http_status(:unprocessable_content)
          expect(wish.reload.recipient_ids).to eq [lea.id]
        end
      end

      it 'also refuses it once the group gift is bought' do
        wish.complete!(bob)
        wish.mark_bought!
        make_creator(bob)
        put "/api/v1/gift_ideas/#{wish.id}", params: { gift_idea: { recipient_ids: [lea.id, marc.id] } },
                                             headers: auth_headers(bob)

        expect(response).to have_http_status(:unprocessable_content)
      end

      def make_creator(user)
        wish.update_columns(created_by_id: user.id) # rubocop:disable Rails/SkipsModelValidations
      end
    end

    describe 'PUT /api/v1/gift_ideas/:id/contribution' do
      it 'adds the share of the current user' do
        put "/api/v1/gift_ideas/#{wish.id}/contribution", params: { amount: 20 }, headers: auth_headers(bob)

        expect(response).to have_http_status(:ok)
        expect(wish.share_of(bob)).to eq 20
      end

      it 'changes an existing share' do
        put "/api/v1/gift_ideas/#{wish.id}/contribution", params: { amount: 10 }, headers: auth_headers(marc)
        expect(wish.share_of(marc)).to eq 10
      end

      it 'refuses to go over the goal and says what is left' do
        put "/api/v1/gift_ideas/#{wish.id}/contribution", params: { amount: 31 }, headers: auth_headers(bob)

        expect(response).to have_http_status(:unprocessable_content)
        expect(json['remaining']).to eq '30.0'
        expect(wish.share_of(bob)).to eq 0
      end

      it 'answers 422, not 500, to an amount that is not a single value' do
        put "/api/v1/gift_ideas/#{wish.id}/contribution", params: { amount: { a: 1 } }, headers: auth_headers(bob)
        expect(response).to have_http_status(:unprocessable_content)

        put "/api/v1/gift_ideas/#{wish.id}/contribution", params: { amount: [1, 2] }, headers: auth_headers(bob)
        expect(response).to have_http_status(:unprocessable_content)
      end

      it 'refuses a zero amount' do
        put "/api/v1/gift_ideas/#{wish.id}/contribution", params: { amount: 0 }, headers: auth_headers(bob)
        expect(response).to have_http_status(:unprocessable_content)
      end

      it 'answers 404 to the parent of the managed recipient' do
        put "/api/v1/gift_ideas/#{wish.id}/contribution", params: { amount: 10 }, headers: auth_headers(alice)

        expect(response).to have_http_status(:not_found)
        expect(wish.share_of(alice)).to eq 0
      end

      it 'answers 404 to an outsider' do
        put "/api/v1/gift_ideas/#{wish.id}/contribution", params: { amount: 10 }, headers: auth_headers(create(:user))
        expect(response).to have_http_status(:not_found)
      end
    end

    describe 'POST /api/v1/gift_ideas/:id/contribution/complete' do
      it 'funds the rest' do
        post "/api/v1/gift_ideas/#{wish.id}/contribution/complete", headers: auth_headers(bob)

        expect(response).to have_http_status(:ok)
        expect(json.dig('giftIdea', 'group_gift')).to include('my_share' => '30.0', 'funded' => true)
      end
    end

    describe 'DELETE /api/v1/gift_ideas/:id/contribution' do
      it 'withdraws the share of the current user' do
        delete "/api/v1/gift_ideas/#{wish.id}/contribution", headers: auth_headers(marc)

        expect(response).to have_http_status(:ok)
        expect(wish.participants).to eq [claire]
      end

      it 'is forbidden to a non participant' do
        delete "/api/v1/gift_ideas/#{wish.id}/contribution", headers: auth_headers(bob)
        expect(response).to have_http_status(:forbidden)
      end
    end

    describe 'PATCH /api/v1/gift_ideas/:id/group_gift' do
      it 'lets the organizer hand over and change the goal' do
        patch "/api/v1/gift_ideas/#{wish.id}/group_gift", params: { organizer_id: marc.id, goal: 150 },
                                                          headers: auth_headers(claire)

        expect(response).to have_http_status(:ok)
        expect(wish.reload).to have_attributes(organizer: marc, goal_amount: 150)
      end

      it 'answers 422 to a goal that is not a single value' do
        patch "/api/v1/gift_ideas/#{wish.id}/group_gift", params: { goal: { a: 1 } }, headers: auth_headers(claire)
        expect(response).to have_http_status(:unprocessable_content)
      end

      it 'refuses an organizer who cannot take part' do
        patch "/api/v1/gift_ideas/#{wish.id}/group_gift", params: { organizer_id: alice.id },
                                                          headers: auth_headers(claire)

        expect(response).to have_http_status(:unprocessable_content)
        expect(wish.reload.organizer).to eq claire
      end

      it 'is forbidden to other participants' do
        patch "/api/v1/gift_ideas/#{wish.id}/group_gift", params: { goal: 90 }, headers: auth_headers(marc)
        expect(response).to have_http_status(:forbidden)
      end
    end

    describe 'PUT /api/v1/gift_ideas/:id/cancel_purchase' do
      it 'lets the organizer cancel the group gift' do
        put "/api/v1/gift_ideas/#{wish.id}/cancel_purchase", headers: auth_headers(claire)

        expect(response).to have_http_status(:ok)
        expect(wish.reload.status).to eq 'available'
      end
    end

    describe 'PUT /api/v1/gift_ideas/:id/mark_as_bought' do
      it 'is refused to the organizer until the goal is reached' do
        put "/api/v1/gift_ideas/#{wish.id}/mark_as_bought", headers: auth_headers(claire)
        expect(response).to have_http_status(:forbidden)

        wish.complete!(bob)
        put "/api/v1/gift_ideas/#{wish.id}/mark_as_bought", headers: auth_headers(claire)
        expect(response).to have_http_status(:ok)
        expect(wish.reload.status).to eq 'bought'
      end
    end
  end
end
