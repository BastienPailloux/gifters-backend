# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Occasion::GiftProgress, type: :model do
  let(:group) { create(:group) }
  let(:me) { create(:user, name: 'Moi') }
  let(:lea) { create(:user, name: 'Léa') }
  let(:marc) { create(:user, name: 'Marc') }
  let(:claire) { create(:user, name: 'Claire') }
  let(:occasion) { create(:occasion, group: group, title: 'Noël chez Mamie') }

  before { [me, lea, marc, claire].each { |u| create(:membership, user: u, group: group) } }

  def gift_for(recipient, status:, buyer: nil, on: occasion)
    create(:gift_idea, :with_recipient, recipient: recipient, created_by: buyer || create(:user),
                                        status: status, buyer: buyer, occasion: on)
  end

  def progress_for(viewer)
    described_class.new(occasion, viewer)
  end

  def status_of(progress, user)
    progress.rows.find { |row| row.user == user }.status
  end

  describe 'status per person' do
    it 'is "found" when someone reserved a gift for this occasion' do
      gift_for(lea, status: 'reserved', buyer: marc)
      expect(status_of(progress_for(me), lea)).to eq(:found)
    end

    it 'is "found" when someone bought a gift for this occasion' do
      gift_for(lea, status: 'bought', buyer: marc)
      expect(status_of(progress_for(me), lea)).to eq(:found)
    end

    it 'is "reserved by you" when the viewer reserved or bought the gift' do
      gift_for(lea, status: 'reserved', buyer: marc)
      gift_for(lea, status: 'bought', buyer: me)
      expect(status_of(progress_for(me), lea)).to eq(:reserved_by_you)
    end

    it 'is "nothing yet" with only ideas nobody reserved' do
      gift_for(lea, status: 'available')
      expect(status_of(progress_for(me), lea)).to eq(:nothing_yet)
    end

    it 'ignores gifts for another occasion or for "always"' do
      gift_for(lea, status: 'bought', buyer: marc, on: create(:occasion, group: group))
      gift_for(lea, status: 'bought', buyer: marc, on: nil)
      expect(status_of(progress_for(me), lea)).to eq(:nothing_yet)
    end

    it 'hides the viewer own line' do
      gift_for(me, status: 'bought', buyer: lea)
      expect(status_of(progress_for(me), me)).to eq(:hidden)
    end
  end

  describe '"X sur Y" counter' do
    it 'counts the people who already have a gift, out of the others' do
      gift_for(lea, status: 'reserved', buyer: marc)
      gift_for(marc, status: 'bought', buyer: me)
      gift_for(claire, status: 'available')

      progress = progress_for(me)
      expect(progress.found_count).to eq(2)
      expect(progress.total).to eq(3)
    end

    it 'never tells the viewer whether a gift was found for them' do
      gift_for(lea, status: 'reserved', buyer: marc)
      without = progress_for(me)
      expected = [without.found_count, without.total, without.rows.map { |r| [r.user.id, r.status] }]

      gift_for(me, status: 'reserved', buyer: lea)
      gift_for(me, status: 'bought', buyer: claire)
      with = progress_for(me)

      expect([with.found_count, with.total, with.rows.map { |r| [r.user.id, r.status] }]).to eq(expected)
    end

    it 'still shows the viewer to the others' do
      gift_for(me, status: 'reserved', buyer: lea)
      progress = progress_for(marc)
      expect(status_of(progress, me)).to eq(:found)
      expect(progress.found_count).to eq(1)
      expect(progress.total).to eq(3)
    end

    it 'counts only the celebrated member for a birthday' do
      birthday = create(:occasion, group: group, kind: 'birthday', title: nil, celebrated_user: lea)
      create(:gift_idea, :with_recipient, recipient: lea, status: 'reserved', buyer: marc, occasion: birthday)

      progress = described_class.new(birthday, me)
      expect([progress.found_count, progress.total]).to eq([1, 1])
      expect(described_class.new(birthday, lea).total).to eq(0)
    end
  end
end
