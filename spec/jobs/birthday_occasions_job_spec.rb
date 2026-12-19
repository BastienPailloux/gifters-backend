# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BirthdayOccasionsJob, type: :job do
  it 'syncs the automatic birthdays' do
    expect(Occasion).to receive(:sync_birthdays!)
    described_class.perform_now
  end
end
