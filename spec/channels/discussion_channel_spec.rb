# frozen_string_literal: true

require 'rails_helper'

# Diffusion en direct de la discussion d'un cadeau (GIF-11) : chaque abonnement revérifie
# que la personne voit la discussion.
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
  let(:stream_name) { "#{idea.to_gid_param}:comments" }

  before { [alice, bob, paul].each { |user| create(:membership, user: user, group: circle) } }

  def subscribe_as(user, gift_idea_id: idea.id, signed: Turbo::StreamsChannel.signed_stream_name([idea, :comments]))
    stub_connection(current_user: user)
    subscribe(gift_idea_id: gift_idea_id, signed_stream_name: signed)
  end

  it 'streams the discussion to a member who sees it' do
    subscribe_as(bob)

    expect(subscription).to be_confirmed
    expect(subscription).to have_stream_from(stream_name)
  end

  it 'rejects the recipient, even with a valid signed stream name' do
    subscribe_as(paul)

    expect(subscription).to be_rejected
  end

  it 'rejects someone who no longer sees the gift' do
    subscribe_as(create(:user))

    expect(subscription).to be_rejected
  end

  it 'rejects a forged or mismatched stream name' do
    other = build(:gift_idea, created_by: alice, recipients: [paul]).tap { |i| i.save!(validate: false) }

    subscribe_as(bob, signed: 'forged')
    expect(subscription).to be_rejected

    subscribe_as(bob, gift_idea_id: other.id)
    expect(subscription).to be_rejected
  end
end
