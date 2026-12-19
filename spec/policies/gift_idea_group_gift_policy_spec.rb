# frozen_string_literal: true

require 'rails_helper'

# Droits sur un cadeau à plusieurs (GIF-10).
RSpec.describe GiftIdeaPolicy, 'cadeau à plusieurs', type: :policy do
  subject { described_class }

  let(:circle) { create(:group) }
  let(:alice) { create(:user, name: 'Alice') }
  let(:lea) { create(:managed_user, name: 'Léa', parent: alice) }
  let(:bob) { create(:user, name: 'Bob') }
  let(:claire) { create(:user, name: 'Claire') }
  let(:marc) { create(:user, name: 'Marc') }
  let(:outsider) { create(:user) }

  let(:wish) do
    idea = build(:gift_idea, created_by: alice, recipients: [lea], price: 120, group_gift_allowed: true)
    idea.save!(validate: false)
    idea
  end

  before do
    [alice, lea, bob, claire, marc].each { |u| create(:membership, user: u, group: circle) }
  end

  permissions :start_group_gift? do
    it 'allows a member of the circle on an available gift open to a group gift' do
      expect(subject).to permit(bob, wish)
    end

    it 'refuses the recipient, the parents of a managed recipient and outsiders' do
      [lea, alice, outsider].each { |user| expect(subject).not_to permit(user, wish) }
    end

    it 'refuses a wish not open to a group gift' do
      wish.update_columns(group_gift_allowed: false) # rubocop:disable Rails/SkipsModelValidations
      expect(subject).not_to permit(bob, wish)
    end

    it 'refuses a gift reserved by someone else, allows it for the person who reserved it' do
      wish.reserve!(marc)
      expect(subject).not_to permit(bob, wish)
      expect(subject).to permit(marc, wish)
    end
  end

  context 'with a group gift organized by Claire' do
    before do
      wish.start_group_gift!(claire, amount: 50)
      wish.contribute!(marc, 40)
    end

    permissions :show_group_gift?, :contribute? do
      it 'allows members of the circle' do
        [bob, claire, marc].each { |user| expect(subject).to permit(user, wish) }
      end

      it 'refuses the recipient, the parents of a managed recipient and outsiders' do
        [lea, alice, outsider].each { |user| expect(subject).not_to permit(user, wish) }
      end
    end

    permissions :complete? do
      it 'allows members while something is left to fund' do
        expect(subject).to permit(bob, wish)
        wish.complete!(bob)
        expect(subject).not_to permit(marc, wish)
      end
    end

    permissions :withdraw? do
      it 'allows participants only' do
        expect(subject).to permit(marc, wish)
        expect(subject).not_to permit(bob, wish)
      end
    end

    permissions :manage_group_gift? do
      it 'allows the organizer only' do
        expect(subject).to permit(claire, wish)
        [bob, marc, alice, lea].each { |user| expect(subject).not_to permit(user, wish) }
      end
    end

    permissions :mark_bought? do
      it 'waits for the goal to be reached, then allows the organizer only' do
        expect(subject).not_to permit(claire, wish)
        wish.complete!(bob)
        expect(subject).to permit(claire, wish)
        [bob, marc, alice].each { |user| expect(subject).not_to permit(user, wish) }
      end
    end

    permissions :cancel_reservation? do
      it 'allows the organizer to cancel the group gift' do
        expect(subject).to permit(claire, wish)
        expect(subject).not_to permit(marc, wish)
      end
    end

    permissions :reserve? do
      it 'is refused to everybody' do
        [bob, marc, outsider].each { |user| expect(subject).not_to permit(user, wish) }
      end
    end

    context 'once bought' do
      before do
        wish.complete!(bob)
        wish.mark_bought!
      end

      permissions :show?, :show_group_gift? do
        it 'stays visible to participants, to see who owes what' do
          [bob, claire, marc].each { |user| expect(subject).to permit(user, wish) }
        end
      end

      permissions :contribute?, :withdraw?, :manage_group_gift? do
        it 'is closed' do
          [bob, claire, marc].each { |user| expect(subject).not_to permit(user, wish) }
        end
      end
    end
  end
end
