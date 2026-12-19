# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Occasion, 'automatic birthdays', type: :model do
  let(:today) { Date.new(2026, 12, 19) }
  let(:family) { create(:group) }
  let(:friends) { create(:group) }

  around { |example| travel_to(today) { example.run } }

  def birthdays_of(user)
    Occasion.birthdays.where(celebrated_user: user)
  end

  describe '.birthday_date_in' do
    it 'keeps the day and month in the given year' do
      expect(Occasion.birthday_date_in(Date.new(1990, 3, 12), 2027)).to eq(Date.new(2027, 3, 12))
    end

    it 'moves a February 29 to February 28 in a common year' do
      expect(Occasion.birthday_date_in(Date.new(1992, 2, 29), 2027)).to eq(Date.new(2027, 2, 28))
    end

    it 'keeps February 29 in a leap year' do
      expect(Occasion.birthday_date_in(Date.new(1992, 2, 29), 2028)).to eq(Date.new(2028, 2, 29))
    end
  end

  describe '.next_birthday_date' do
    it 'is this year when the birthday is still to come' do
      expect(Occasion.next_birthday_date(Date.new(1990, 12, 25), from: today)).to eq(Date.new(2026, 12, 25))
    end

    it 'is today when the birthday is today' do
      expect(Occasion.next_birthday_date(Date.new(1990, 12, 19), from: today)).to eq(today)
    end

    it 'is next year when the birthday has passed' do
      expect(Occasion.next_birthday_date(Date.new(1990, 3, 12), from: today)).to eq(Date.new(2027, 3, 12))
    end

    it 'handles a February 29 birthday in a common year' do
      expect(Occasion.next_birthday_date(Date.new(2000, 2, 29), from: today)).to eq(Date.new(2027, 2, 28))
    end
  end

  describe '.sync_birthdays!' do
    let(:lea) { create(:user, name: 'Léa', birthday: Date.new(1990, 3, 12)) }

    before do
      create(:membership, user: lea, group: family)
      create(:membership, user: lea, group: friends)
      Occasion.delete_all
    end

    it 'creates the next birthday in every circle of the member' do
      Occasion.sync_birthdays!

      expect(birthdays_of(lea).pluck(:group_id)).to contain_exactly(family.id, friends.id)
      occasion = birthdays_of(lea).first
      expect(occasion.date).to eq(Date.new(2027, 3, 12))
      expect(occasion).to be_auto_generated
      expect(occasion.title).to be_nil
    end

    it 'is idempotent' do
      Occasion.sync_birthdays!
      expect { Occasion.sync_birthdays! }.not_to change(Occasion, :count)
    end

    it 'creates nothing for a member without a birthday' do
      nobody = create(:user, birthday: nil)
      create(:membership, user: nobody, group: family)
      Occasion.sync_birthdays!
      expect(birthdays_of(nobody)).to be_empty
    end

    it 'creates the February 28 birthday of a member born on February 29' do
      leap = create(:user, birthday: Date.new(2000, 2, 29))
      create(:membership, user: leap, group: family)
      Occasion.sync_birthdays!
      expect(birthdays_of(leap).pluck(:date)).to eq([Date.new(2027, 2, 28)])
    end

    it 'creates the following year once the birthday has passed' do
      Occasion.sync_birthdays!
      Occasion.sync_birthdays!(from: Date.new(2027, 3, 13))

      expect(birthdays_of(lea).where(group: family).pluck(:date))
        .to contain_exactly(Date.new(2027, 3, 12), Date.new(2028, 3, 12))
    end

    it 'covers managed members too' do
      child = create(:managed_user, birthday: Date.new(2018, 1, 5))
      create(:membership, user: child, group: family)
      Occasion.sync_birthdays!
      expect(birthdays_of(child).pluck(:date)).to eq([Date.new(2027, 1, 5)])
    end
  end

  describe 'reconciliation (concurrent changes)' do
    let(:lea) { create(:user, birthday: Date.new(1990, 3, 12)) }

    before { create(:membership, user: lea, group: family) }

    it 'moves a stale upcoming birthday to the current date instead of adding a second one' do
      birthdays_of(lea).first.update!(date: Date.new(2027, 1, 1))
      Occasion.sync_birthdays!
      expect(birthdays_of(lea).pluck(:date)).to eq([Date.new(2027, 3, 12)])
    end

    it 'merges duplicate upcoming birthdays and keeps their gifts' do
      stale = Occasion.create!(group: family, kind: 'birthday', celebrated_user: lea,
                               date: Date.new(2027, 1, 1), auto_generated: true)
      gift = create(:gift_idea, occasion: stale)

      Occasion.sync_birthdays!

      expect(birthdays_of(lea).pluck(:date)).to eq([Date.new(2027, 3, 12)])
      expect(gift.reload.occasion).to eq(birthdays_of(lea).first)
    end

    it 'reads the birthday from the database, not from a stale object' do
      stale_lea = User.find(lea.id)
      lea.update!(birthday: Date.new(1990, 5, 1))
      Occasion.ensure_birthday!(stale_lea, family.id)
      expect(birthdays_of(lea).pluck(:date)).to eq([Date.new(2027, 5, 1)])
    end

    it 'creates nothing for a membership removed meanwhile' do
      Membership.find_by(user: lea, group: family).destroy
      Occasion.ensure_birthday!(lea, family.id)
      expect(birthdays_of(lea)).to be_empty
    end
  end

  describe 'membership lifecycle' do
    let(:lea) { create(:user, birthday: Date.new(1990, 3, 12)) }

    it 'creates the birthday when a member joins a circle' do
      create(:membership, user: lea, group: family)
      expect(birthdays_of(lea).pluck(:group_id, :date)).to eq([[family.id, Date.new(2027, 3, 12)]])
    end

    it 'removes the upcoming birthday of a member who leaves the circle' do
      membership = create(:membership, user: lea, group: family)
      create(:membership, user: lea, group: friends)

      membership.destroy

      expect(birthdays_of(lea).pluck(:group_id)).to eq([friends.id])
    end

    it 'keeps past birthdays of a member who leaves the circle' do
      membership = create(:membership, user: lea, group: family)
      past = create(:occasion, group: family, kind: 'birthday', title: nil, celebrated_user: lea,
                               date: Date.new(2026, 3, 12), auto_generated: true)

      membership.destroy

      expect(Occasion.exists?(past.id)).to be(true)
    end

    it 'does not recreate the birthday of a member who left' do
      membership = create(:membership, user: lea, group: family)
      membership.destroy
      Occasion.sync_birthdays!
      expect(birthdays_of(lea)).to be_empty
    end

    it 'leaves alone a birthday occasion created by hand' do
      membership = create(:membership, user: lea, group: family)
      manual = create(:occasion, group: family, kind: 'birthday', title: 'Les 40 ans de Léa',
                                 celebrated_user: lea, date: Date.new(2027, 6, 1))
      membership.destroy
      expect(Occasion.exists?(manual.id)).to be(true)
    end
  end

  describe 'birthday change' do
    let(:lea) { create(:user, birthday: Date.new(1990, 3, 12)) }

    before { create(:membership, user: lea, group: family) }

    it 'moves the upcoming automatic birthday' do
      lea.update!(birthday: Date.new(1990, 5, 1))
      expect(birthdays_of(lea).pluck(:date)).to eq([Date.new(2027, 5, 1)])
    end

    it 'removes the upcoming automatic birthday when the date is cleared' do
      lea.update!(birthday: nil)
      expect(birthdays_of(lea)).to be_empty
    end

    it 'keeps the gifts linked to an automatic birthday that moved' do
      occasion = birthdays_of(lea).first
      gift = create(:gift_idea, occasion: occasion)
      lea.update!(birthday: Date.new(1990, 5, 1))
      expect(gift.reload.occasion).to eq(birthdays_of(lea).first)
    end
  end
end
