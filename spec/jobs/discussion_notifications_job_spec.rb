# frozen_string_literal: true

require 'rails_helper'

RSpec.describe DiscussionNotificationsJob, type: :job do
  it 'notifies the followers of the discussion' do
    allow(NewUi).to receive(:enabled?).and_return(true)
    idea = build(:gift_idea).tap { |gift| gift.save!(validate: false) }
    allow(Notification::Discussion).to receive(:deliver_all!)

    described_class.perform_now(idea)

    expect(Notification::Discussion).to have_received(:deliver_all!).with(idea)
  end

  it 'gives up when NEW_UI was switched off meanwhile' do
    idea = build(:gift_idea).tap { |gift| gift.save!(validate: false) }
    allow(Notification::Discussion).to receive(:deliver_all!)
    allow(NewUi).to receive(:enabled?).and_return(false)

    described_class.perform_now(idea)

    expect(Notification::Discussion).not_to have_received(:deliver_all!)
  end
end
