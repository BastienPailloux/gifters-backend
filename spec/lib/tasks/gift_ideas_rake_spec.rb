# frozen_string_literal: true

require 'rails_helper'
require 'rake'

RSpec.describe 'gift_ideas:status_report' do
  before(:all) do
    Rails.application.load_tasks unless Rake::Task.task_defined?('gift_ideas:status_report')
  end

  let(:task) { Rake::Task['gift_ideas:status_report'] }

  before { task.reenable }

  it 'compte les idées par statut et celles avec acheteur' do
    create_list(:gift_idea, 2, status: 'available')
    create(:gift_idea, status: 'reserved', buyer: create(:user))

    expect { task.invoke }.to output(
      /available: 2.*reserved: 1.*with_buyer: 1/m
    ).to_stdout
  end
end
