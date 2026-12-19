# frozen_string_literal: true

require 'rails_helper'

# Souhait (le créateur est destinataire, ou parent d'un destinataire) vs idée secrète,
# et matrice de visibilité par statut.
RSpec.describe GiftIdea, 'souhaits et visibilité' do
  let(:circle) { create(:group) }
  let(:alice) { create(:user, name: 'Alice') }
  let(:lea) { create(:managed_user, name: 'Léa', parent: alice) }
  let(:bob) { create(:user, name: 'Bob') }
  let(:carla) { create(:user, name: 'Carla') }
  let(:dan) { create(:user, name: 'Dan') }

  before do
    [alice, lea, bob, carla, dan].each { |u| create(:membership, user: u, group: circle) }
  end

  def idea_for(creator, recipients, status: 'available', buyer: nil)
    idea = build(:gift_idea, created_by: creator, status: status, buyer: buyer, recipients: Array(recipients))
    idea.save!(validate: false)
    idea
  end

  status_cases = {
    'available' => nil,
    'reserved' => :carla,
    'shared' => :carla,
    'bought' => :carla
  }

  # visible_to? (Ruby) et visible_to_user (SQL) doivent toujours répondre pareil.
  def expect_visible(user, idea, expected)
    in_scope = GiftIdea.visible_to_user(user).exists?(idea.id)

    expect(idea.reload.visible_to?(user)).to be(expected), "visible_to?(#{user.name}) attendu #{expected}"
    expect(in_scope).to be(expected), "visible_to_user(#{user.name}) attendu #{expected}"
  end

  # Visibilité via la policy (Scope + show?), qui ajoute les règles parent/enfant.
  def expect_policy_visible(user, idea, expected)
    in_scope = GiftIdeaPolicy::Scope.new(user, GiftIdea).resolve.exists?(idea.id)

    expect(GiftIdeaPolicy.new(user, idea).show?).to be(expected), "show?(#{user.name}) attendu #{expected}"
    expect(in_scope).to be(expected), "Scope(#{user.name}) attendu #{expected}"
  end

  describe '#wish? / #secret_idea? / .wishes' do
    let!(:own_wish) { idea_for(alice, alice) }
    let!(:child_wish) { idea_for(alice, lea) }
    let!(:secret) { idea_for(bob, alice) }

    it 'is a wish when the creator is a recipient' do
      expect(own_wish.wish?).to be(true)
      expect(own_wish.secret_idea?).to be(false)
    end

    it 'is a wish when the creator is the parent of a recipient' do
      expect(child_wish.wish?).to be(true)
    end

    it 'is a secret idea when the creator is not a recipient' do
      expect(secret.wish?).to be(false)
      expect(secret.secret_idea?).to be(true)
    end

    it 'scopes wishes in SQL' do
      expect(GiftIdea.wishes).to contain_exactly(own_wish, child_wish)
    end
  end

  status_cases.each do |status, buyer_name|
    context "when #{status}" do
      let(:buyer) { buyer_name && public_send(buyer_name) }

      describe "souhait d'Alice pour elle-même" do
        let(:idea) { idea_for(alice, alice, status: status, buyer: buyer) }

        it 'is visible to Alice (recipient and creator)' do
          expect_visible(alice, idea, true)
        end

        it "is visible to Bob unless bought (#{status == 'bought' ? 'invisible' : 'visible'})" do
          expect_visible(bob, idea, status != 'bought')
        end

        it 'is visible to Carla' do
          expect_visible(carla, idea, true)
        end
      end

      describe 'idée secrète de Bob pour Alice' do
        let(:idea) { idea_for(bob, alice, status: status, buyer: buyer) }

        it 'is invisible to Alice (recipient)' do
          expect_visible(alice, idea, false)
          expect_policy_visible(alice, idea, false)
        end

        it 'is visible to Carla' do
          expect_visible(carla, idea, true)
        end

        it 'is visible to Bob (creator)' do
          expect_visible(bob, idea, true)
        end
      end

      describe 'souhait de Léa (créé par Alice)' do
        let(:idea) { idea_for(alice, lea, status: status, buyer: buyer) }

        it 'is visible to Alice (parent) through the policy' do
          expect_policy_visible(alice, idea, true)
        end

        it 'is visible to Léa (recipient)' do
          expect_visible(lea, idea, true)
          expect_policy_visible(lea, idea, true)
        end
      end

      describe 'idée secrète de Bob pour Léa' do
        let(:idea) { idea_for(bob, lea, status: status, buyer: buyer) }

        it 'is visible to Alice (parent) through the policy' do
          expect_policy_visible(alice, idea, true)
        end

        it 'is invisible to Léa (recipient)' do
          expect_visible(lea, idea, false)
          expect_policy_visible(lea, idea, false)
        end
      end

      describe "souhait commun d'Alice et Dan (créé par Alice)" do
        let(:idea) { idea_for(alice, [alice, dan], status: status, buyer: buyer) }

        it 'is visible to Dan (co-recipient)' do
          expect_visible(dan, idea, true)
        end
      end
    end
  end
end
