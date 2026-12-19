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

RSpec.describe 'gift_ideas:normalize_legacy_statuses' do
  before(:all) do
    Rails.application.load_tasks unless Rake::Task.task_defined?('gift_ideas:normalize_legacy_statuses')
  end

  let(:task) { Rake::Task['gift_ideas:normalize_legacy_statuses'] }
  let(:buyer) { create(:user) }

  before { task.reenable }

  # Statut écrit sans validation, comme l'ancien code pendant la fenêtre de déploiement.
  def idea_with_raw_status(status, buyer: nil)
    idea = create(:gift_idea)
    idea.update_columns(status: status, buyer_id: buyer&.id) # rubocop:disable Rails/SkipsModelValidations
    idea
  end

  it 'maps proposed to available and buying to reserved, keeping the buyer, and prints counts' do
    proposed = idea_with_raw_status('proposed')
    buying = idea_with_raw_status('buying', buyer: buyer)

    expect { task.invoke }.to output(/proposed -> available: 1.*buying -> reserved: 1/m).to_stdout
    expect(proposed.reload.status).to eq('available')
    expect(buying.reload).to have_attributes(status: 'reserved', buyer_id: buyer.id)
  end

  it 'leaves the other statuses untouched' do
    ideas = %w[available reserved shared bought].map do |status|
      idea_with_raw_status(status, buyer: status == 'available' ? nil : buyer)
    end

    expect { task.invoke }.to output(/proposed -> available: 0.*buying -> reserved: 0/m).to_stdout
    expect(ideas.map { |i| i.reload.status }).to eq(%w[available reserved shared bought])
  end

  it 'is idempotent' do
    idea_with_raw_status('proposed')
    expect { task.invoke }.to output(/proposed -> available: 1/).to_stdout
    task.reenable

    expect { task.invoke }.to output(/proposed -> available: 0.*buying -> reserved: 0/m).to_stdout
  end

  it 'does not touch updated_at' do
    idea = idea_with_raw_status('proposed')
    idea.update_columns(updated_at: 3.days.ago) # rubocop:disable Rails/SkipsModelValidations
    before = idea.reload.updated_at

    expect { task.invoke }.to output.to_stdout
    expect(idea.reload.updated_at).to eq(before)
  end
end
