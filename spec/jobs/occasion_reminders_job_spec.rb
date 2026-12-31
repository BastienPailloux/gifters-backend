# frozen_string_literal: true

require 'rails_helper'

RSpec.describe OccasionRemindersJob, type: :job do
  before { allow(Occasion::Reminders).to receive(:deliver_due!) }

  it 'delivers what is due when NEW_UI is on' do
    allow(NewUi).to receive(:enabled?).and_return(true)

    described_class.perform_now

    expect(Occasion::Reminders).to have_received(:deliver_due!)
  end

  it 'sends nothing while NEW_UI is off (the e-mails link to the Rails UI)' do
    described_class.perform_now

    expect(Occasion::Reminders).not_to have_received(:deliver_due!)
  end

  it 'is scheduled every day in production' do
    recurring = YAML.load_file(Rails.root.join('config/recurring.yml'))

    expect(recurring.dig('production', 'occasion_reminders', 'class')).to eq('OccasionRemindersJob')
  end
end
