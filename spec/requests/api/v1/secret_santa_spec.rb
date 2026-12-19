# frozen_string_literal: true

require 'rails_helper'

# Tirage au sort d'une occasion via l'API (GIF-12).
RSpec.describe 'Api::V1 tirage au sort', type: :request do
  include ActiveJob::TestHelper

  let(:circle) { create(:group) }
  let(:admin) { create(:user, name: 'Admin') }
  let(:alice) { create(:user, name: 'Alice') }
  let(:lea) { create(:managed_user, name: 'Léa', parent: alice) }
  let(:bob) { create(:user, name: 'Bob') }
  let(:marc) { create(:user, name: 'Marc') }
  let(:outsider) { create(:user) }
  let(:occasion) { create(:occasion, group: circle, title: 'Noël', secret_santa: true, budget: 40) }
  let(:path) { "/api/v1/occasions/#{occasion.id}/secret_santa" }

  before do
    create(:membership, :admin, user: admin, group: circle)
    [alice, lea, bob, marc].each { |u| create(:membership, user: u, group: circle) }
    occasion.configure_secret_santa!(participant_ids: [alice.id, lea.id, bob.id, marc.id])
  end

  def json
    response.parsed_body['secretSanta']
  end

  describe 'GET /api/v1/occasions/:id/secret_santa' do
    it 'shows a participant only their own target, with a link to its wish list' do
      occasion.draw!
      receiver = occasion.secret_santa_assignments.find_by(giver: bob).receiver

      get path, headers: auth_headers(bob)

      expect(response).to have_http_status(:ok)
      expect(json).to include('enabled' => true, 'drawn' => true, 'budget' => '40.0')
      expect(json['assignments']).to eq [{
        'giver' => { 'id' => bob.id, 'name' => 'Bob' },
        'receiver' => { 'id' => receiver.id, 'name' => receiver.name },
        'wishlist_path' => "/api/v1/gift_ideas?for_user_id=#{receiver.id}"
      }]
    end

    it 'shows a parent the target of their managed child too' do
      occasion.draw!
      get path, headers: auth_headers(alice)

      expect(json['assignments'].map { |a| a.dig('giver', 'name') }).to contain_exactly('Alice', 'Léa')
    end

    it 'shows the admin that the draw is done, but none of the pairs' do
      occasion.draw!
      get path, headers: auth_headers(admin)

      expect(json).to include('drawn' => true, 'assignments' => [], 'can_draw' => true, 'can_configure' => true)
      expect(json['participants'].pluck('name')).to contain_exactly('Alice', 'Léa', 'Bob', 'Marc')
    end

    it 'gives the exclusions to the admin only' do
      occasion.configure_secret_santa!(exclusions: [[alice.id, bob.id]])

      get path, headers: auth_headers(admin)
      expect(json['exclusions']).to eq [{ 'user_id' => alice.id, 'excluded_user_id' => bob.id }]

      get path, headers: auth_headers(marc)
      expect(json).not_to have_key('exclusions')
      expect(json).to include('can_draw' => false, 'can_configure' => false)
    end

    it 'answers 404 to someone outside the circle' do
      get path, headers: auth_headers(outsider)
      expect(response).to have_http_status(:not_found)
    end

    it 'requires a token' do
      get path
      expect(response).to have_http_status(:unauthorized)
    end
  end

  describe 'PATCH /api/v1/occasions/:id/secret_santa' do
    let(:params) do
      { enabled: true, budget: 25, participant_ids: [alice.id, bob.id, marc.id],
        exclusions: [{ user_id: bob.id, excluded_user_id: alice.id }] }
    end

    it 'lets the admin set participants, common budget and exclusions' do
      patch path, params: params, headers: auth_headers(admin), as: :json

      expect(response).to have_http_status(:ok)
      expect(json).to include('budget' => '25.0', 'drawn' => false)
      expect(json['participants'].pluck('name')).to contain_exactly('Alice', 'Bob', 'Marc')
      first, second = [alice.id, bob.id].sort
      expect(json['exclusions']).to eq [{ 'user_id' => first, 'excluded_user_id' => second }]
    end

    it 'clears the exclusions with an empty list' do
      occasion.configure_secret_santa!(exclusions: [[alice.id, bob.id]])
      patch path, params: { exclusions: [] }, headers: auth_headers(admin), as: :json

      expect(occasion.secret_santa_exclusions.reload).to be_empty
    end

    it 'answers 422 to an exclusion with someone outside the circle' do
      patch path, params: { exclusions: [{ user_id: alice.id, excluded_user_id: outsider.id }] },
                  headers: auth_headers(admin), as: :json

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body['errors']).to be_present
      expect(response.parsed_body['code']).to eq 'invalid'
    end

    it 'answers 422 when enabling it on a birthday' do
      birthday = create(:occasion, :birthday, group: circle)
      patch "/api/v1/occasions/#{birthday.id}/secret_santa", params: { enabled: true },
                                                             headers: auth_headers(admin), as: :json

      expect(response).to have_http_status(:unprocessable_content)
    end

    context 'with malformed parameters, it answers 422 and changes nothing' do
      before { occasion.configure_secret_santa!(exclusions: [[alice.id, bob.id]]) }

      {
        'exclusions as nested arrays' => { exclusions: [[1, 2]] },
        'an exclusion missing a person' => { exclusions: [{ user_id: 1 }] },
        'exclusions that are not a list' => { exclusions: 'x' },
        'participant ids that are not a list' => { participant_ids: 5 },
        'participant ids that are not ids' => { participant_ids: [{ id: 1 }] },
        'enabled that is not a boolean' => { enabled: 'maybe' }
      }.each do |label, bad|
        it "refuses #{label}" do
          patch path, params: bad, headers: auth_headers(admin), as: :json

          expect(response).to have_http_status(:unprocessable_content)
          expect(response.parsed_body).to include('code' => 'invalid_parameter')
          expect(occasion.secret_santa_exclusions.reload.map(&:pair)).to eq [[alice.id, bob.id].sort]
          expect(occasion.occasion_participants.reload.size).to eq 4
        end
      end
    end

    it 'is refused to a plain member' do
      patch path, params: params, headers: auth_headers(bob), as: :json
      expect(response).to have_http_status(:forbidden)
    end
  end

  describe 'POST /api/v1/occasions/:id/secret_santa/draw' do
    it 'lets the admin draw, and notifies the participants' do
      expect { post "#{path}/draw", headers: auth_headers(admin) }
        .to have_enqueued_mail(SecretSantaMailer, :drawn).exactly(3).times # Alice (et Léa), Bob, Marc

      expect(response).to have_http_status(:ok)
      expect(json).to include('drawn' => true, 'assignments' => [])
      expect(occasion.secret_santa_assignments.count).to eq 4
    end

    it 'lets the admin redo the draw' do
      occasion.draw!
      expect { post "#{path}/draw", headers: auth_headers(admin) }
        .to have_enqueued_mail(SecretSantaMailer, :drawn).with(occasion, bob, redraw: true)
      expect(response).to have_http_status(:ok)
    end

    it 'answers 422 with a clear message when the exclusions make it impossible' do
      occasion.configure_secret_santa!(participant_ids: [alice.id, bob.id, marc.id], exclusions: [[alice.id, bob.id]])
      post "#{path}/draw", headers: auth_headers(admin)

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body).to include('code' => 'impossible')
      expect(response.parsed_body['errors'].first).to start_with('Draw impossible')
    end

    it 'answers 422 once the occasion is past' do
      occasion.draw!
      travel_to(occasion.date + 1)
      post "#{path}/draw", headers: auth_headers(admin)

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body['code']).to eq 'past'
    end

    it 'is refused to a plain member, without drawing' do
      post "#{path}/draw", headers: auth_headers(bob)

      expect(response).to have_http_status(:forbidden)
      expect(occasion.reload).not_to be_drawn
    end
  end
end
