# frozen_string_literal: true

require 'rails_helper'

# Message de la discussion d'un cadeau (GIF-11).
RSpec.describe Comment do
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

  it 'is valid with a body, a gift and an author' do
    expect(described_class.new(gift_idea: idea, user: bob, body: 'Je prends la taille M ?')).to be_valid
  end

  it 'requires a body, stripped of surrounding blanks' do
    comment = described_class.new(gift_idea: idea, user: bob, body: "  \n ")
    expect(comment).not_to be_valid
    expect(comment.errors).to include(:body)
  end

  it 'strips the body' do
    expect(described_class.create!(gift_idea: idea, user: bob, body: "  Ok !\n").body).to eq('Ok !')
  end

  it 'limits the body length' do
    comment = described_class.new(gift_idea: idea, user: bob, body: 'a' * (described_class::MAX_LENGTH + 1))
    expect(comment).not_to be_valid
    expect(comment.errors).to include(:body)
  end

  it 'refuses an author who cannot see the discussion' do
    comment = described_class.new(gift_idea: idea, user: paul, body: 'Coucou')
    expect(comment).not_to be_valid
    expect(comment.errors).to include(:user)
  end

  it 'is ordered from oldest to newest on the gift' do
    second = described_class.create!(gift_idea: idea, user: bob, body: 'Deux', created_at: 1.minute.ago)
    first = described_class.create!(gift_idea: idea, user: alice, body: 'Un', created_at: 2.minutes.ago)
    expect(idea.comments.reload).to eq([first, second])
  end

  it 'is destroyed with its gift' do
    described_class.create!(gift_idea: idea, user: bob, body: 'Ok')
    expect { idea.destroy }.to change(described_class, :count).by(-1)
  end

  it 'is destroyed with its author' do
    described_class.create!(gift_idea: idea, user: bob, body: 'Ok')
    expect { bob.destroy }.to change(described_class, :count).by(-1)
  end

  describe 'live updates' do
    let(:stream) { "#{idea.to_gid_param}:comments" } # Turbo stream name of [idea, :comments]

    it 'appends the message and updates the counter for everyone who listens' do
      expect { described_class.create!(gift_idea: idea, user: bob, body: 'Ok pour moi') }
        .to have_broadcasted_to(stream).with(a_string_including('action="append"', 'Ok pour moi'))
        .and have_broadcasted_to(stream).with(a_string_including('action="update"', ' · 1'))
    end

    it 'removes the message and updates the counter once deleted' do
      comment = described_class.create!(gift_idea: idea, user: bob, body: 'Oups')
      expect { comment.destroy! }
        .to have_broadcasted_to(stream).with(a_string_including('action="remove"', "comment_#{comment.id}"))
        .and have_broadcasted_to(stream).with(a_string_including('action="update"'))
    end
  end

  describe 'notification (GIF-16)' do
    let(:claire) { create(:user) }

    before { create(:membership, user: claire, group: circle) }

    it 'publishes comment.created' do
      events = []
      callback = ->(*, payload) { events << payload[:comment] }
      ActiveSupport::Notifications.subscribed(callback, 'comment.created') do
        described_class.create!(gift_idea: idea, user: bob, body: 'Ok')
      end
      expect(events.map(&:body)).to eq(['Ok'])
    end

    it 'is for those who follow the gift: creator, buyer, participants, earlier writers, not the author' do
      idea.update_columns(buyer_id: claire.id, status: 'reserved') # rubocop:disable Rails/SkipsModelValidations
      marc = create(:user).tap { |user| create(:membership, user: user, group: circle) }
      described_class.create!(gift_idea: idea, user: marc, body: 'Un')
      comment = described_class.create!(gift_idea: idea, user: bob, body: 'Deux')

      expect(comment.followers).to contain_exactly(alice, claire, marc)
    end

    it 'never notifies someone who no longer sees the discussion' do
      described_class.create!(gift_idea: idea, user: claire, body: 'Un')
      idea.recipients << claire
      comment = described_class.create!(gift_idea: idea, user: bob, body: 'Deux')

      expect(comment.followers).to contain_exactly(alice)
    end
  end
end
