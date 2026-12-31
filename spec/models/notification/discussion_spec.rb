# frozen_string_literal: true

require 'rails_helper'

# « Messages sur les cadeaux que je suis » (GIF-16) : les messages d'une discussion arrivés depuis
# la dernière notification (ou depuis que la personne a écrit), regroupés en un seul e-mail.
RSpec.describe Notification::Discussion, type: :model do
  include ActiveJob::TestHelper

  let(:circle) { create(:group) }
  let(:alice) { create(:user, name: 'Alice') }
  let(:bob) { create(:user, name: 'Bob') }
  let(:claire) { create(:user, name: 'Claire') }
  let(:paul) { create(:user, name: 'Paul') }
  let(:idea) do
    build(:gift_idea, created_by: alice, recipients: [paul]).tap { |gift| gift.save!(validate: false) }
  end

  before { [alice, bob, claire, paul].each { |user| create(:membership, user: user, group: circle) } }

  def say(user, body)
    Comment.create!(gift_idea: idea, user: user, body: body)
  end

  def notified
    Notification.where(kind: 'discussion').map(&:user)
  end

  describe 'when a message is written' do
    it 'schedules the notifications of the gift a few minutes later, to gather the next ones' do
      allow(NewUi).to receive(:enabled?).and_return(true)

      expect { say(bob, 'Je prends ?') }
        .to have_enqueued_job(DiscussionNotificationsJob).with(idea)
        .at(a_value_within(5.seconds).of(described_class::DELAY.from_now))
    end

    it 'schedules nothing while NEW_UI is off (the e-mail links to the Rails UI)' do
      expect { say(bob, 'Je prends ?') }.not_to have_enqueued_job(DiscussionNotificationsJob)
    end
  end

  describe '.deliver_all!' do
    it 'notifies the followers of the gift, never the author nor the recipient' do
      say(bob, 'Je prends ?')

      expect { described_class.deliver_all!(idea) }.to have_enqueued_mail(NotificationMailer, :discussion).once
      expect(notified).to contain_exactly(alice)
      expect(Notification.last).to have_attributes(subject: idea)
    end

    it 'gathers several messages in one notification' do
      first = say(bob, 'Un')
      last = say(bob, 'Deux')

      described_class.deliver_all!(idea)

      expect(Notification.last.data).to eq('after_id' => 0, 'last_id' => last.id)
      expect(described_class.comments_for(Notification.last)).to eq([first, last])
    end

    it 'never notifies twice for the same messages (idempotent)' do
      say(bob, 'Un')
      described_class.deliver_all!(idea)

      expect { described_class.deliver_all!(idea) }.not_to(change(Notification, :count))
    end

    it 'only tells about the messages written since the previous notification' do
      say(bob, 'Un')
      described_class.deliver_all!(idea)
      later = say(bob, 'Deux')

      described_class.deliver_all!(idea)

      expect(described_class.comments_for(Notification.last_for(alice, 'discussion'))).to eq([later])
    end

    it 'skips what was written before the person answered (they read it)' do
      say(bob, 'Un')
      say(alice, 'Oui')

      described_class.deliver_all!(idea)

      expect(notified).to contain_exactly(bob)
      expect(described_class.comments_for(Notification.last).map(&:body)).to eq(['Oui'])
    end

    it 'respects the preference' do
      alice.update!(notify_discussions: false)
      say(bob, 'Un')

      described_class.deliver_all!(idea)

      expect(notified).to be_empty
    end
  end

  it 'is deleted with the gift' do
    say(bob, 'Un')
    described_class.deliver_all!(idea)

    expect { idea.destroy! }.to change(Notification, :count).by(-1)
  end
end
