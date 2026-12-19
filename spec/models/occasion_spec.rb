# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Occasion, type: :model do
  let(:group) { create(:group) }

  describe 'associations' do
    it { should belong_to(:group) }
    it { should belong_to(:celebrated_user).class_name('User').optional }
    it { should have_many(:occasion_participants).dependent(:destroy) }
    it { should have_many(:gift_ideas).dependent(:nullify) }
  end

  describe 'validations' do
    it { should validate_presence_of(:date) }
    it { should validate_inclusion_of(:kind).in_array(Occasion::KINDS) }
    it { should validate_numericality_of(:budget).is_greater_than_or_equal_to(0).allow_nil }

    it 'requires a title unless it is a birthday' do
      occasion = build(:occasion, group: group, title: nil)
      expect(occasion).not_to be_valid
      expect(occasion.errors[:title]).to be_present
    end

    it 'requires a celebrated user for a birthday' do
      occasion = build(:occasion, group: group, kind: 'birthday', title: nil, celebrated_user: nil)
      expect(occasion).not_to be_valid
      expect(occasion.errors[:celebrated_user]).to be_present
    end

    it 'requires the celebrated user to be a member of the circle' do
      outsider = create(:user)
      occasion = build(:occasion, group: group, kind: 'birthday', title: nil, celebrated_user: outsider)
      expect(occasion).not_to be_valid
      expect(occasion.errors[:celebrated_user]).to be_present
    end

    it 'refuses a celebrated user for a christmas' do
      lea = create(:user)
      create(:membership, user: lea, group: group)
      occasion = build(:occasion, group: group, kind: 'christmas', celebrated_user: lea)
      expect(occasion).not_to be_valid
      expect(occasion.errors[:celebrated_user]).to be_present
    end

    it 'accepts a celebrated user for a wedding' do
      lea = create(:user)
      create(:membership, user: lea, group: group)
      expect(build(:occasion, :wedding, group: group, celebrated_user: lea)).to be_valid
    end

    it 'is valid for a birthday of a member without title' do
      expect(build(:occasion, :birthday, group: group)).to be_valid
    end
  end

  describe '#display_title' do
    it 'returns the title when present' do
      expect(build(:occasion, title: 'Noël chez Mamie').display_title).to eq('Noël chez Mamie')
    end

    it 'builds a localized title for a birthday, without the birth year' do
      lea = create(:user, name: 'Léa', birthday: Date.new(1990, 3, 12))
      create(:membership, user: lea, group: group)
      occasion = build(:occasion, group: group, kind: 'birthday', title: nil, celebrated_user: lea)

      I18n.with_locale(:fr) { expect(occasion.display_title).to eq('Anniversaire de Léa') }
      I18n.with_locale(:en) { expect(occasion.display_title).to eq("Léa's birthday") }
      expect(occasion.display_title).not_to include('1990')
    end
  end

  describe '#days_until' do
    it 'counts the days left before the occasion' do
      occasion = build(:occasion, date: Date.new(2026, 12, 24))
      expect(occasion.days_until(Date.new(2026, 12, 17))).to eq(7)
      expect(occasion.days_until(Date.new(2026, 12, 24))).to eq(0)
    end

    it 'defaults to today' do
      travel_to(Date.new(2026, 12, 19)) do
        expect(build(:occasion, date: Date.new(2026, 12, 25)).days_until).to eq(6)
      end
    end
  end

  describe 'participants and recipients' do
    let(:alice) { create(:user) }
    let(:bob) { create(:user) }
    let(:carol) { create(:user) }

    before { [alice, bob, carol].each { |u| create(:membership, user: u, group: group) } }

    it 'includes the whole circle by default' do
      occasion = create(:occasion, group: group)
      expect(occasion.participants).to contain_exactly(alice, bob, carol)
    end

    it 'can be restricted to some members' do
      occasion = create(:occasion, group: group)
      occasion.occasion_participants.create!(user: alice)
      occasion.occasion_participants.create!(user: bob)
      expect(occasion.participants).to contain_exactly(alice, bob)
    end

    it 'refuses a participant who is not in the circle' do
      occasion = create(:occasion, group: group)
      participant = occasion.occasion_participants.build(user: create(:user))
      expect(participant).not_to be_valid
      expect(participant.errors[:user]).to be_present
    end

    it 'forgets the selection of a member who left, even if they come back' do
      occasion = create(:occasion, group: group)
      occasion.occasion_participants.create!(user: alice)
      occasion.occasion_participants.create!(user: bob)

      Membership.find_by(user: bob, group: group).destroy
      create(:membership, user: bob, group: group)

      expect(occasion.reload.participants).to contain_exactly(alice)
    end

    it 'drops a participant who left the circle' do
      occasion = create(:occasion, group: group)
      occasion.occasion_participants.create!(user: alice)
      occasion.occasion_participants.create!(user: bob)
      Membership.find_by(user: bob, group: group).destroy
      expect(occasion.reload.participants).to contain_exactly(alice)
    end

    it 'gifts the participants for a christmas' do
      expect(create(:occasion, group: group).recipients).to contain_exactly(alice, bob, carol)
    end

    it 'gifts only the celebrated member for a birthday' do
      occasion = create(:occasion, group: group, kind: 'birthday', title: nil, celebrated_user: alice)
      expect(occasion.recipients).to contain_exactly(alice)
    end
  end

  describe '.upcoming_for / .next_for' do
    let(:user) { create(:user) }
    let(:other_group) { create(:group) }
    let(:foreign_group) { create(:group) }

    before do
      create(:membership, user: user, group: group)
      create(:membership, user: user, group: other_group)
    end

    it 'returns the next occasions across all of the user circles, soonest first' do
      travel_to(Date.new(2026, 12, 19)) do
        past = create(:occasion, group: group, date: Date.new(2026, 12, 1))
        later = create(:occasion, group: group, date: Date.new(2027, 2, 14))
        sooner = create(:occasion, group: other_group, date: Date.new(2026, 12, 24))
        today = create(:occasion, group: other_group, date: Date.new(2026, 12, 19))
        create(:occasion, group: foreign_group, date: Date.new(2026, 12, 20))

        expect(Occasion.upcoming_for(user)).to eq([today, sooner, later])
        expect(Occasion.upcoming_for(user)).not_to include(past)
        expect(Occasion.next_for(user)).to eq(today)
      end
    end

    it 'includes the circles of the managed children of the user' do
      child = create(:managed_user, parent: user)
      create(:membership, user: child, group: foreign_group)
      childs = create(:occasion, group: foreign_group, date: Date.current + 3)
      expect(Occasion.upcoming_for(user)).to include(childs)
    end

    it 'returns nil when nothing is coming' do
      expect(Occasion.next_for(user)).to be_nil
    end
  end
end
