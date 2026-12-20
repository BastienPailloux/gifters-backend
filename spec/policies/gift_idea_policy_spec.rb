# frozen_string_literal: true

require 'rails_helper'

RSpec.describe GiftIdeaPolicy, type: :policy do
  subject { described_class }

  let(:user) { create(:user) }
  let(:other_user) { create(:user) }
  let(:child_user) { create(:managed_user, parent: user) }
  let(:recipient_user) { create(:user) }
  let(:group) { create(:group) }

  before do
    # Create a group with members so they can share gift ideas
    group.memberships.create(user: user, role: 'member')
    group.memberships.create(user: other_user, role: 'member')
    group.memberships.create(user: recipient_user, role: 'member')
  end

  let(:gift_idea) do
    idea = create(:gift_idea, created_by: other_user)
    idea.gift_recipients.create(user: recipient_user)
    idea
  end

  permissions :index?, :create? do
    it 'allows any authenticated user' do
      expect(subject).to permit(user, GiftIdea)
    end
  end

  permissions :show? do
    context 'when gift idea is created by the user' do
      let(:own_gift) do
        idea = create(:gift_idea, created_by: user)
        idea.gift_recipients.create(user: recipient_user)
        idea
      end

      it 'grants access' do
        expect(subject).to permit(user, own_gift)
      end
    end

    context 'when gift idea is created by the user\'s child' do
      let(:child_gift) do
        idea = create(:gift_idea, created_by: child_user)
        idea.gift_recipients.create(user: recipient_user)
        idea
      end

      it 'grants access' do
        expect(subject).to permit(user, child_gift)
      end
    end

    context 'when gift idea is for the user\'s child' do
      let(:gift_for_child) do
        idea = create(:gift_idea, created_by: other_user)
        idea.gift_recipients.create(user: child_user)
        idea
      end

      it 'grants access' do
        expect(subject).to permit(user, gift_for_child)
      end
    end

    context 'when gift idea has no relationship to the user' do
      let(:unrelated_user) { create(:user) }
      let(:unrelated_gift) do
        idea = create(:gift_idea, created_by: unrelated_user)
        idea.gift_recipients.create(user: unrelated_user)
        idea
      end

      it 'denies access' do
        expect(subject).not_to permit(user, unrelated_gift)
      end
    end
  end

  permissions :update?, :destroy? do
    context 'when user is the creator' do
      let(:own_gift) do
        idea = create(:gift_idea, created_by: user)
        idea.gift_recipients.create(user: recipient_user)
        idea
      end

      it 'grants access' do
        expect(subject).to permit(user, own_gift)
      end
    end

    context 'when user\'s child is the creator' do
      let(:child_gift) do
        idea = create(:gift_idea, created_by: child_user)
        idea.gift_recipients.create(user: recipient_user)
        idea
      end

      it 'grants access' do
        expect(subject).to permit(user, child_gift)
      end
    end

    context 'when user is not the creator' do
      it 'denies access' do
        expect(subject).not_to permit(user, gift_idea)
      end
    end
  end

  permissions :mark_as_buying? do
    let(:proposed_gift) do
      idea = GiftIdea.new(title: 'Test Gift', status: 'available', created_by: other_user)
      idea.recipients << recipient_user
      idea.save(validate: false)
      idea
    end

    context 'when user can see the gift and is not a recipient' do
      before do
        # Make gift visible by sharing a group
        group.memberships.create(user: user, role: 'member')
      end

      it 'grants access' do
        expect(subject).to permit(user, proposed_gift)
      end
    end

    context 'when user is a recipient' do
      let(:unrelated_creator) { create(:user) }
      let(:gift_for_user) do
        # Create a separate group so the gift is visible but user is still a recipient
        separate_group = create(:group)
        separate_group.memberships.create(user: user, role: 'member')
        separate_group.memberships.create(user: unrelated_creator, role: 'member')

        idea = create(:gift_idea, created_by: unrelated_creator, status: 'available')
        idea.gift_recipients.create(user: user)
        idea
      end

      it 'denies access' do
        expect(subject).not_to permit(user, gift_for_user)
      end
    end

    context 'when user\'s child is a recipient' do
      let(:gift_for_child) do
        idea = GiftIdea.new(title: 'Test Gift', status: 'available', created_by: other_user)
        idea.recipients << child_user
        idea.save(validate: false)
        idea
      end

      it 'allows parent to buy gift for their child' do
        expect(subject).to permit(user, gift_for_child)
      end
    end

    context 'when gift is already bought' do
      let(:bought_gift) do
        idea = create(:gift_idea, created_by: other_user, status: 'bought')
        idea.gift_recipients.create(user: recipient_user)
        idea
      end

      it 'denies access' do
        expect(subject).not_to permit(user, bought_gift)
      end
    end
  end

  permissions :mark_as_bought? do
    let(:buying_gift) do
      idea = create(:gift_idea, created_by: other_user, status: 'reserved', buyer: user)
      idea.gift_recipients.create(user: recipient_user)
      idea
    end

    context 'when user is the buyer' do
      it 'grants access' do
        expect(subject).to permit(user, buying_gift)
      end
    end

    context 'when user is the creator' do
      let(:own_gift) do
        idea = create(:gift_idea, created_by: user, status: 'available')
        idea.gift_recipients.create(user: recipient_user)
        idea
      end

      it 'grants access' do
        expect(subject).to permit(user, own_gift)
      end
    end

    context 'when user\'s child is the creator' do
      let(:child_gift) do
        idea = create(:gift_idea, created_by: child_user, status: 'available')
        idea.gift_recipients.create(user: recipient_user)
        idea
      end

      it 'grants access' do
        expect(subject).to permit(user, child_gift)
      end
    end

    context 'when gift is already bought' do
      let(:bought_gift) do
        idea = create(:gift_idea, created_by: other_user, status: 'bought')
        idea.gift_recipients.create(user: recipient_user)
        idea
      end

      it 'denies access' do
        expect(subject).not_to permit(user, bought_gift)
      end
    end
  end

  permissions :cancel_buying? do
    context 'when user is the buyer and status is buying' do
      let(:buying_gift) do
        idea = create(:gift_idea, created_by: other_user, status: 'reserved', buyer: user)
        idea.gift_recipients.create(user: recipient_user)
        idea
      end

      it 'grants access' do
        expect(subject).to permit(user, buying_gift)
      end
    end

    context 'when user is not the buyer' do
      let(:buying_gift) do
        idea = create(:gift_idea, created_by: other_user, status: 'reserved', buyer: other_user)
        idea.gift_recipients.create(user: recipient_user)
        idea
      end

      it 'denies access' do
        expect(subject).not_to permit(user, buying_gift)
      end
    end

    context 'when status is not buying' do
      let(:proposed_gift) do
        idea = create(:gift_idea, created_by: other_user, status: 'available')
        idea.gift_recipients.create(user: recipient_user)
        idea
      end

      it 'denies access' do
        expect(subject).not_to permit(user, proposed_gift)
      end
    end
  end

  describe 'reservation actions' do
    let(:circle) { create(:group) }
    let(:alice) { create(:user) }
    let(:lea) { create(:managed_user, parent: alice) }
    let(:bob) { create(:user) }
    let(:carla) { create(:user) }

    before { [alice, lea, bob, carla].each { |u| create(:membership, user: u, group: circle) } }

    def idea_for(creator, recipients, status: 'available', buyer: nil)
      idea = build(:gift_idea, created_by: creator, status: status, buyer: buyer, recipients: Array(recipients))
      idea.save!(validate: false)
      idea
    end

    def policy_for(user, idea)
      described_class.new(user, idea)
    end

    describe 'purchase actions for a recipient of a wish' do
      %w[available reserved bought].each do |status|
        it "are all denied to the recipient when #{status}" do
          idea = idea_for(alice, alice, status: status, buyer: status == 'available' ? nil : carla)
          pol = policy_for(alice, idea)
          expect([pol.reserve?, pol.mark_bought?, pol.cancel_reservation?, pol.cancel_purchase?,
                  pol.mark_as_buying?, pol.mark_as_bought?, pol.cancel_buying?]).to all(be(false))
        end
      end
    end

    describe '#reserve?' do
      it 'allows another member on an available wish' do
        expect(policy_for(bob, idea_for(alice, alice)).reserve?).to be(true)
      end

      it 'denies when already reserved' do
        idea = idea_for(alice, alice, status: 'reserved', buyer: carla)
        expect(policy_for(bob, idea).reserve?).to be(false)
      end

      it 'denies the recipient' do
        expect(policy_for(alice, idea_for(alice, alice)).reserve?).to be(false)
      end

      it 'allows the parent on a managed child wish' do
        expect(policy_for(alice, idea_for(alice, lea)).reserve?).to be(true)
      end

      it 'keeps mark_as_buying? as an alias' do
        expect(policy_for(bob, idea_for(alice, alice)).mark_as_buying?).to be(true)
      end
    end

    describe '#cancel_reservation?' do
      let(:idea) { idea_for(alice, alice, status: 'reserved', buyer: carla) }

      it 'allows the buyer' do
        expect(policy_for(carla, idea).cancel_reservation?).to be(true)
      end

      it 'allows the buyer parent' do
        child_idea = idea_for(carla, bob, status: 'reserved', buyer: lea)
        expect(policy_for(alice, child_idea).cancel_reservation?).to be(true)
      end

      it 'denies another member' do
        expect(policy_for(bob, idea).cancel_reservation?).to be(false)
      end

      context 'when reserved by a guest (link sharing)' do
        let(:guest) { create(:guest_user) }
        let(:guest_idea) { idea_for(alice, alice, status: 'reserved', buyer: guest) }

        it 'allows a non-recipient circle member to free it' do
          expect(policy_for(bob, guest_idea).cancel_reservation?).to be(true)
        end

        it 'denies the recipient' do
          expect(policy_for(alice, guest_idea).cancel_reservation?).to be(false)
        end

        it 'denies a user who cannot see the wish' do
          expect(policy_for(create(:user), guest_idea).cancel_reservation?).to be(false)
        end

        it 'does not apply to shared or bought wishes' do
          bought = idea_for(alice, alice, status: 'bought', buyer: guest)
          expect(policy_for(bob, bought).cancel_reservation?).to be(false)
        end

        it 'keeps the current rule for a standard buyer (third party denied)' do
          expect(policy_for(bob, idea).cancel_reservation?).to be(false)
        end
      end

      it 'keeps cancel_purchase? and cancel_buying? as aliases' do
        expect(policy_for(carla, idea).cancel_purchase?).to be(true)
        expect(policy_for(carla, idea).cancel_buying?).to be(true)
      end

      context 'when reserved by a guest, through cancel_purchase? (API endpoint)' do
        let(:guest) { create(:guest_user) }
        let(:guest_idea) { idea_for(alice, alice, status: 'reserved', buyer: guest) }

        it 'allows a non-recipient circle member to free it' do
          expect(policy_for(bob, guest_idea).cancel_purchase?).to be(true)
        end

        it 'denies the recipient' do
          expect(policy_for(alice, guest_idea).cancel_purchase?).to be(false)
        end

        it 'keeps a wish bought by a guest buyer-only' do
          bought = idea_for(alice, alice, status: 'bought', buyer: guest)
          expect(policy_for(bob, bought).cancel_purchase?).to be(false)
        end
      end
    end

    describe '#mark_bought?' do
      let(:idea) { idea_for(alice, alice, status: 'reserved', buyer: carla) }

      it 'allows the buyer' do
        expect(policy_for(carla, idea).mark_bought?).to be(true)
        expect(policy_for(carla, idea).mark_as_bought?).to be(true)
      end

      it 'denies the recipient' do
        other = idea_for(bob, alice, status: 'reserved', buyer: carla)
        expect(policy_for(alice, other).mark_bought?).to be(false)
      end
    end

    describe '#update? / #destroy? for the buyer' do
      it 'denies the buyer on a wish they reserved (it would reveal it is held)' do
        idea = idea_for(alice, alice, status: 'reserved', buyer: carla)
        expect([policy_for(carla, idea).update?, policy_for(carla, idea).destroy?]).to eq([false, false])
      end

      it "denies the buyer's parent on a wish reserved by their managed child" do
        idea = idea_for(bob, bob, status: 'reserved', buyer: lea)
        expect([policy_for(alice, idea).update?, policy_for(alice, idea).destroy?]).to eq([false, false])
      end

      it 'still allows the buyer on a secret idea they reserved' do
        idea = idea_for(bob, alice, status: 'reserved', buyer: carla)
        expect([policy_for(carla, idea).update?, policy_for(carla, idea).destroy?]).to eq([true, true])
      end

      it "still allows the buyer's parent on a secret idea reserved by their managed child" do
        idea = idea_for(carla, bob, status: 'reserved', buyer: lea)
        expect([policy_for(alice, idea).update?, policy_for(alice, idea).destroy?]).to eq([true, true])
      end

      it 'still allows the creator of the wish' do
        idea = idea_for(alice, alice, status: 'reserved', buyer: carla)
        expect([policy_for(alice, idea).update?, policy_for(alice, idea).destroy?]).to eq([true, true])
      end
    end
  end

  describe '.can_create_for_recipient?' do
    context 'when creator and recipient are the same' do
      it 'returns true' do
        expect(described_class.can_create_for_recipient?(user, user)).to be true
      end
    end

    context 'when creator and recipient share a group' do
      before do
        group.memberships.create(user: user, role: 'member')
        group.memberships.create(user: recipient_user, role: 'member')
      end

      it 'returns true' do
        expect(described_class.can_create_for_recipient?(user, recipient_user)).to be true
      end
    end

    context 'when creator is the parent of recipient' do
      it 'returns true' do
        expect(described_class.can_create_for_recipient?(user, child_user)).to be true
      end
    end

    context 'when recipient is the parent of creator (child creates for parent)' do
      it 'returns true' do
        expect(described_class.can_create_for_recipient?(child_user, user)).to be true
      end
    end

    context 'when there is no relationship' do
      let(:unrelated_user) { create(:user) }

      it 'returns false' do
        expect(described_class.can_create_for_recipient?(user, unrelated_user)).to be false
      end
    end
  end

  describe 'Scope' do
    before do
      # Ajouter child_user au groupe pour les tests de scope
      group.memberships.create(user: child_user, role: 'member')
    end

    # Un cadeau créé par user (visible directement via created_by_user)
    let!(:own_gift) do
      idea = create(:gift_idea, created_by: user)
      idea.gift_recipients.create(user: recipient_user)
      idea
    end

    # Un cadeau créé par un enfant de user
    let!(:child_created_gift) do
      idea = create(:gift_idea, created_by: child_user)
      idea.gift_recipients.create(user: recipient_user)
      idea
    end

    # Un cadeau dont un enfant de user est le destinataire
    let!(:gift_for_child) do
      idea = create(:gift_idea, created_by: other_user)
      idea.gift_recipients.create(user: child_user)
      idea
    end

    # Un cadeau sans relation avec user
    let!(:unrelated_gift) do
      unrelated_user = create(:user)
      idea = create(:gift_idea, created_by: unrelated_user)
      idea.gift_recipients.create(user: unrelated_user)
      idea
    end

    it 'returns gift ideas created by user, created by children, or for children' do
      resolved = Pundit.policy_scope!(user, GiftIdea)
      resolved_ids = resolved.pluck(:id)

      # Devrait inclure les cadeaux créés par user
      expect(resolved_ids).to include(own_gift.id)
      # Devrait inclure les cadeaux créés par les enfants
      expect(resolved_ids).to include(child_created_gift.id)
      # Devrait inclure les cadeaux pour les enfants
      expect(resolved_ids).to include(gift_for_child.id)
      # Ne devrait PAS inclure les cadeaux sans relation
      expect(resolved_ids).not_to include(unrelated_gift.id)
    end
  end
end

# Visibilité des souhaits et idées secrètes au niveau policy (Scope + show?), qui ajoute
# les règles parent / enfant géré au scope du modèle.
RSpec.describe GiftIdeaPolicy, 'visibilité souhaits / idées secrètes', type: :policy do
  let(:circle) { create(:group) }
  let(:alice) { create(:user, name: 'Alice') }
  let(:lea) { create(:managed_user, name: 'Léa', parent: alice) }
  let(:bob) { create(:user, name: 'Bob') }
  let(:carla) { create(:user, name: 'Carla') }

  before do
    [alice, lea, bob, carla].each { |u| create(:membership, user: u, group: circle) }
  end

  def idea_for(creator, recipients, status: 'available', buyer: nil)
    idea = build(:gift_idea, created_by: creator, status: status, buyer: buyer, recipients: Array(recipients))
    idea.save!(validate: false)
    idea
  end

  def expect_policy_visible(user, idea, expected)
    in_scope = GiftIdeaPolicy::Scope.new(user, GiftIdea).resolve.exists?(idea.id)

    expect(described_class.new(user, idea).show?).to be(expected), "show?(#{user.name}) attendu #{expected}"
    expect(in_scope).to be(expected), "Scope(#{user.name}) attendu #{expected}"
  end

  { 'available' => false, 'reserved' => true, 'shared' => true, 'bought' => true }.each do |status, with_buyer|
    context "when #{status}" do
      let(:buyer) { with_buyer ? carla : nil }

      it "keeps Bob's secret idea for Alice invisible to Alice" do
        expect_policy_visible(alice, idea_for(bob, alice, status: status, buyer: buyer), false)
      end

      it "shows Léa's wish (created by Alice) to Alice and Léa" do
        idea = idea_for(alice, lea, status: status, buyer: buyer)
        expect_policy_visible(alice, idea, true)
        expect_policy_visible(lea, idea, true)
      end

      it "shows Bob's secret idea for Léa alone to Alice (parent), not to Léa" do
        idea = idea_for(bob, lea, status: status, buyer: buyer)
        expect_policy_visible(alice, idea, true)
        expect_policy_visible(lea, idea, false)
      end

      it "hides Bob's secret idea for Alice and Léa from Alice (she is a recipient)" do
        expect_policy_visible(alice, idea_for(bob, [alice, lea], status: status, buyer: buyer), false)
      end

      it "shows Alice's wish to another member (Bob) unless bought" do
        expect_policy_visible(bob, idea_for(alice, alice, status: status, buyer: buyer), status != 'bought')
      end

      it "shows Alice's wish to its reserver (Carla) in every status" do
        reserver_idea = idea_for(alice, alice, status: status, buyer: carla)
        expect_policy_visible(carla, reserver_idea, true)
      end

      it 'keeps an idea created by Léa for Alice visible to Alice (existing rule)' do
        expect_policy_visible(alice, idea_for(lea, alice, status: status, buyer: buyer), true)
      end
    end
  end
end
