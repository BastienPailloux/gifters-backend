# frozen_string_literal: true

require 'rails_helper'

# Journal des notifications envoyées (GIF-16) : une ligne par personne et par clé, pour ne jamais
# envoyer deux fois le même rappel quand un job repasse ; chaque canal (e-mail, push GIF-29) la
# reçoit.
RSpec.describe Notification, type: :model do
  include ActiveJob::TestHelper

  let(:user) { create(:user) }
  let(:occasion) { create(:occasion) }

  describe '.deliver_once!' do
    it 'records the notification and hands it to every channel' do
      channel = class_double(Notification::Channels::Email, deliver: nil, deliverable_to?: true)
      allow(described_class).to receive(:channels).and_return([channel])

      notification = described_class.deliver_once!(user: user, kind: 'occasion_reminder', key: 'k1',
                                                   subject: occasion, data: { 'offset' => 30 })

      expect(notification).to be_persisted
      expect(notification).to have_attributes(user: user, kind: 'occasion_reminder', subject: occasion,
                                              data: { 'offset' => 30 })
      expect(channel).to have_received(:deliver).with(notification)
    end

    it 'does nothing the second time for the same person and key' do
      described_class.deliver_once!(user: user, kind: 'occasion_reminder', key: 'k1', subject: occasion)

      again = -> { described_class.deliver_once!(user: user, kind: 'occasion_reminder', key: 'k1', subject: occasion) }

      expect { again.call }.not_to(change { enqueued_jobs.size })
      expect(again.call).to be_nil
      expect(described_class.count).to eq(1)
    end

    it 'keeps the same key apart for two people' do
      described_class.deliver_once!(user: user, kind: 'occasion_reminder', key: 'k1', subject: occasion)
      described_class.deliver_once!(user: create(:user), kind: 'occasion_reminder', key: 'k1', subject: occasion)

      expect(described_class.count).to eq(2)
    end

    it 'skips a channel that cannot reach the person' do
      channel = class_double(Notification::Channels::Email, deliver: nil, deliverable_to?: false)
      allow(described_class).to receive(:channels).and_return([channel])

      described_class.deliver_once!(user: user, kind: 'new_wishes', key: 'k1')

      expect(channel).not_to have_received(:deliver)
    end

    it 'e-mails it by default' do
      deliver = -> { described_class.deliver_once!(user: user, kind: 'occasion_reminder', key: 'k', subject: occasion) }

      expect { deliver.call }.to have_enqueued_mail(NotificationMailer, :occasion_reminder)
    end
  end

  describe '.enabled_for?' do
    it 'follows the preference of the kind' do
      user.update!(notify_new_wishes: false)

      expect(described_class.enabled_for?(user, 'new_wishes')).to be(false)
      expect(described_class.enabled_for?(user, 'occasion_reminder')).to be(true)
      expect(described_class.enabled_for?(user, 'discussion')).to be(true)
    end

    it 'never reaches a profile without an e-mail (managed child, guest)' do
      expect(described_class.enabled_for?(create(:managed_user), 'occasion_reminder')).to be(false)
      expect(described_class.enabled_for?(create(:guest_user), 'occasion_reminder')).to be(false)
    end
  end

  it 'is deleted with its person' do
    described_class.deliver_once!(user: user, kind: 'new_wishes', key: 'k1')

    expect { user.destroy! }.to change(described_class, :count).by(-1)
  end

  it 'is deleted with its occasion' do
    described_class.deliver_once!(user: user, kind: 'occasion_reminder', key: 'k1', subject: occasion)

    expect { occasion.destroy! }.to change(described_class, :count).by(-1)
  end
end
