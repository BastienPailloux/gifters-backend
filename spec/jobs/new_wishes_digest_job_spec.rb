# frozen_string_literal: true

require 'rails_helper'

RSpec.describe NewWishesDigestJob, type: :job do
  before { allow(Notification::NewWishesDigest).to receive(:deliver_all!) }

  it 'delivers what is due when NEW_UI is on' do
    allow(NewUi).to receive(:enabled?).and_return(true)

    described_class.perform_now

    expect(Notification::NewWishesDigest).to have_received(:deliver_all!)
  end

  it 'sends nothing while NEW_UI is off (the e-mails link to the Rails UI)' do
    described_class.perform_now

    expect(Notification::NewWishesDigest).not_to have_received(:deliver_all!)
  end

  it 'is scheduled every day in production' do
    recurring = YAML.load_file(Rails.root.join('config/recurring.yml'))

    expect(recurring.dig('production', 'new_wishes_digest', 'class')).to eq('NewWishesDigestJob')
  end
end
