# frozen_string_literal: true

require 'rails_helper'

# « Nouveaux souhaits dans mes cercles » (GIF-16) : un récapitulatif par jour, jamais un e-mail
# par souhait.
RSpec.describe Notification::NewWishesDigest, type: :model do
  include ActiveJob::TestHelper

  let(:now) { Time.zone.local(2026, 12, 1, 7, 0) }
  let(:circle) { create(:group) }
  let(:claire) { create(:user, name: 'Claire') }
  let(:paul) { create(:user, name: 'Paul') }

  before do
    [claire, paul].each { |user| create(:membership, user: user, group: circle) }
    Activity.delete_all
  end

  def wish(creator, at:)
    travel_to(at) do
      build(:gift_idea, created_by: creator, recipients: [creator]).tap { |idea| idea.save!(validate: false) }
    end
  end

  def deliver(at: now)
    described_class.deliver_all!(now: at)
  end

  it 'sends one digest for all the wishes of the last day' do
    wish(claire, at: now - 3.hours)
    wish(claire, at: now - 20.hours)

    expect { deliver }.to have_enqueued_mail(NotificationMailer, :new_wishes).once
    notification = Notification.find_by!(user: paul)
    expect(notification.data).to eq('since' => (now - 1.day).iso8601, 'before' => now.iso8601)
  end

  it 'sends nothing without new wishes, nor to their author' do
    wish(claire, at: now - 2.days)

    deliver

    expect(Notification.count).to eq(0)
  end

  it 'never sends two digests the same day (idempotent)' do
    wish(claire, at: now - 3.hours)
    deliver
    wish(claire, at: now + 1.minute)

    expect { deliver(at: now + 2.hours) }.not_to(change(Notification, :count))
  end

  it 'starts the next digest where the previous one stopped' do
    wish(claire, at: now - 3.hours)
    deliver
    wish(claire, at: now + 1.hour)

    deliver(at: now + 1.day + 2.hours)

    latest = Notification.last_for(paul, 'new_wishes')
    expect(latest.data['since']).to eq(now.iso8601)
  end

  it 'looks back one week at most' do
    travel_to(now - 30.days) do
      Notification.deliver_once!(user: paul, kind: 'new_wishes', key: 'old',
                                 data: { 'before' => (now - 30.days).iso8601 })
    end
    wish(claire, at: now - 3.hours)

    deliver

    expect(Notification.last_for(paul, 'new_wishes').data['since']).to eq((now - 7.days).iso8601)
  end

  it 'respects the preference' do
    paul.update!(notify_new_wishes: false)
    wish(claire, at: now - 3.hours)

    deliver

    expect(Notification.count).to eq(0)
  end

  it 'also sends it to the parent of a managed child who is in the circle' do
    parent = create(:user)
    create(:membership, user: create(:managed_user, parent: parent), group: circle)

    expect(described_class.recipients).to include(parent, paul, claire)
  end
end
