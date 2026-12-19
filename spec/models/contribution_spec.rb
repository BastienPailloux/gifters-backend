# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Contribution do
  let(:circle) { create(:group) }
  let(:alice) { create(:user) }
  let(:bob) { create(:user) }
  let(:idea) do
    idea = build(:gift_idea, created_by: alice, recipients: [create(:user)], status: 'shared', buyer: alice,
                             goal_amount: 120)
    idea.save!(validate: false)
    idea
  end

  it 'is valid with a positive amount' do
    expect(described_class.new(gift_idea: idea, user: bob, amount: 30)).to be_valid
  end

  it 'requires a strictly positive amount' do
    [nil, 0, -5].each do |amount|
      contribution = described_class.new(gift_idea: idea, user: bob, amount: amount)
      expect(contribution).not_to be_valid
      expect(contribution.errors).to include(:amount)
    end
  end

  it 'is unique per person and gift' do
    described_class.create!(gift_idea: idea, user: bob, amount: 30)
    duplicate = described_class.new(gift_idea: idea, user: bob, amount: 10)
    expect(duplicate).not_to be_valid
    expect { duplicate.save!(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
  end

  it 'is destroyed with its gift and its user' do
    described_class.create!(gift_idea: idea, user: bob, amount: 30)
    expect { bob.destroy }.to change(described_class, :count).by(-1)
  end
end
