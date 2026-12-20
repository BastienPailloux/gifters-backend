# frozen_string_literal: true

require 'rails_helper'

RSpec.describe GiftIdea, '.on_public_list_of' do
  let(:owner) { create(:user) }
  let(:other) { create(:user) }

  def idea(created_by:, recipients:, **attrs)
    create(:gift_idea, created_by: created_by, recipients: recipients, **attrs)
  end

  it 'includes the wishes the owner created for themselves' do
    wish = idea(created_by: owner, recipients: [owner])
    expect(described_class.on_public_list_of(owner)).to contain_exactly(wish)
  end

  it 'includes the wishes a parent created for a managed owner' do
    parent = create(:user)
    child = create(:managed_user, parent: parent)
    wish = idea(created_by: parent, recipients: [child])
    expect(described_class.on_public_list_of(child)).to contain_exactly(wish)
  end

  it 'excludes secret ideas, non available, group gift and multi-recipient wishes' do
    idea(created_by: other, recipients: [owner])
    idea(created_by: owner, recipients: [owner], status: 'reserved', buyer: other)
    idea(created_by: owner, recipients: [owner], status: 'bought', buyer: other)
    idea(created_by: owner, recipients: [owner], status: 'shared', buyer: other)
    idea(created_by: owner, recipients: [owner], group_gift_allowed: true)
    idea(created_by: owner, recipients: [owner, other])

    expect(described_class.on_public_list_of(owner)).to be_empty
  end

  describe 'reserved_by:' do
    let(:guest) { create(:guest_user) }
    let(:other_guest) { create(:guest_user) }

    it 'adds the wishes reserved by this guest only' do
      available = idea(created_by: owner, recipients: [owner])
      mine = idea(created_by: owner, recipients: [owner], status: 'reserved', buyer: guest)
      idea(created_by: owner, recipients: [owner], status: 'reserved', buyer: other_guest)

      expect(described_class.on_public_list_of(owner, reserved_by: guest)).to contain_exactly(available, mine)
    end
  end

  describe 'any_reservation:' do
    it 'adds the reserved wishes of the list, whoever reserved them' do
      available = idea(created_by: owner, recipients: [owner])
      taken = idea(created_by: owner, recipients: [owner], status: 'reserved', buyer: create(:guest_user))
      idea(created_by: owner, recipients: [owner], status: 'bought', buyer: create(:guest_user))

      expect(described_class.on_public_list_of(owner, any_reservation: true)).to contain_exactly(available, taken)
    end
  end
end
