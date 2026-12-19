# frozen_string_literal: true

require 'rails_helper'

# Diffusion en direct de la discussion d'un cadeau (GIF-11) : seul ce canal y abonne, il
# vérifie que la personne voit la discussion à l'abonnement puis à chaque message.
RSpec.describe DiscussionChannel, type: :channel do
  let(:circle) { create(:group) }
  let(:alice) { create(:user) }
  let(:bob) { create(:user) }
  let(:paul) { create(:user) }
  let(:idea) do
    idea = build(:gift_idea, created_by: alice, recipients: [paul])
    idea.save!(validate: false)
    idea
  end

  before { [alice, bob, paul].each { |user| create(:membership, user: user, group: circle) } }

  def subscribe_as(user, gift_idea_id: idea.id)
    stub_connection(current_user: user)
    subscribe(gift_idea_id: gift_idea_id)
  end

  it 'streams the discussion to a member who sees it' do
    subscribe_as(bob)

    expect(subscription).to be_confirmed
    expect(subscription).to have_stream_from(described_class.stream_name(idea.id))
  end

  it 'rejects the recipient' do
    subscribe_as(paul)

    expect(subscription).to be_rejected
  end

  it 'rejects someone who does not see the gift, and an unknown gift' do
    subscribe_as(create(:user))
    expect(subscription).to be_rejected

    subscribe_as(bob, gift_idea_id: 0)
    expect(subscription).to be_rejected
  end

  it 'uses a stream name that Turbo::StreamsChannel never signs, so it cannot be listened to there' do
    expect(described_class.stream_name(idea.id)).not_to include(idea.to_gid_param)
  end

  describe 'once subscribed' do
    before { subscribe_as(bob) }

    # Channel tests stub the streams: call what each broadcast message goes through.
    def broadcast(text)
      subscription.send(:relay, text)
    end

    it 'transmits the messages' do
      broadcast('<turbo-stream>Un</turbo-stream>')

      expect(transmissions).to eq(['<turbo-stream>Un</turbo-stream>'])
    end

    it 'stops transmitting as soon as the listener becomes a recipient' do
      idea.recipients << bob
      broadcast('<turbo-stream>Secret</turbo-stream>')

      expect(transmissions).to be_empty
    end

    it 'stops transmitting as soon as the listener leaves the circle' do
      Membership.find_by!(user: bob, group: circle).destroy!
      broadcast('<turbo-stream>Secret</turbo-stream>')

      expect(transmissions).to be_empty
    end

    it 'stops transmitting once the account of the listener is deleted' do
      bob.destroy!
      broadcast('<turbo-stream>Secret</turbo-stream>')

      expect(transmissions).to be_empty
    end
  end
end
