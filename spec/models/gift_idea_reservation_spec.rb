# frozen_string_literal: true

require 'rails_helper'

# Transitions (réserver, annuler, acheter) et statut affiché selon le spectateur.
RSpec.describe GiftIdea, 'réservation et statut affiché' do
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

  describe '#reserve!' do
    it 'reserves an available idea for the user' do
      idea = idea_for(alice, alice)
      idea.reserve!(carla)
      expect(idea.reload).to have_attributes(status: 'reserved', buyer_id: carla.id)
    end

    it 'raises when the idea is not available' do
      idea = idea_for(alice, alice, status: 'reserved', buyer: bob)
      expect { idea.reserve!(carla) }.to raise_error(GiftIdea::InvalidTransition)
    end

    it 'raises on a stale record already reserved elsewhere, keeping the first buyer' do
      idea = idea_for(alice, alice)
      stale = GiftIdea.find(idea.id)
      idea.reserve!(bob)

      expect { stale.reserve!(carla) }.to raise_error(GiftIdea::InvalidTransition)
      expect(idea.reload).to have_attributes(status: 'reserved', buyer_id: bob.id)
    end

    it 'persists only status and buyer, not other dirty attributes' do
      idea = idea_for(alice, alice)
      original_title = idea.title
      idea.title = 'Titre modifié non sauvé'
      idea.reserve!(carla)

      expect(idea.reload).to have_attributes(title: original_title, status: 'reserved', buyer_id: carla.id)
    end
  end

  describe '#cancel_reservation!' do
    %w[reserved shared bought].each do |status|
      it "makes a #{status} idea available again without buyer" do
        idea = idea_for(alice, alice, status: status, buyer: carla)
        idea.cancel_reservation!
        expect(idea.reload).to have_attributes(status: 'available', buyer_id: nil)
      end
    end

    it 'raises when already available' do
      expect { idea_for(alice, alice).cancel_reservation! }.to raise_error(GiftIdea::InvalidTransition)
    end

    it 'never clears a reservation that changed hands since the record was loaded' do
      idea = idea_for(alice, alice, status: 'reserved', buyer: bob)
      stale = GiftIdea.find(idea.id)
      idea.cancel_reservation!
      idea.reserve!(carla)

      expect { stale.cancel_reservation! }.to raise_error(GiftIdea::InvalidTransition)
      expect(idea.reload).to have_attributes(status: 'reserved', buyer_id: carla.id)
    end

    it 'never clears a gift whose status changed since the record was loaded' do
      idea = idea_for(alice, alice, status: 'reserved', buyer: bob)
      stale = GiftIdea.find(idea.id)
      idea.mark_bought!(bob)

      expect { stale.cancel_reservation! }.to raise_error(GiftIdea::InvalidTransition)
      expect(idea.reload).to have_attributes(status: 'bought', buyer_id: bob.id)
    end
  end

  describe '#mark_bought!' do
    it 'keeps the buyer when reserved' do
      idea = idea_for(alice, alice, status: 'reserved', buyer: carla)
      idea.mark_bought!
      expect(idea.reload).to have_attributes(status: 'bought', buyer_id: carla.id)
    end

    it 'sets the given buyer from available' do
      idea = idea_for(alice, alice)
      idea.mark_bought!(carla)
      expect(idea.reload).to have_attributes(status: 'bought', buyer_id: carla.id)
    end

    it 'raises when already bought' do
      idea = idea_for(alice, alice, status: 'bought', buyer: carla)
      expect { idea.mark_bought! }.to raise_error(GiftIdea::InvalidTransition)
    end
  end

  describe 'legacy methods' do
    it 'mark_as_buying reserves and returns truthy' do
      idea = idea_for(alice, alice)
      expect(idea.mark_as_buying(carla)).to be_truthy
      expect(idea.reload).to have_attributes(status: 'reserved', buyer_id: carla.id)
    end

    it 'mark_as_buying returns false on invalid transition' do
      idea = idea_for(alice, alice, status: 'bought', buyer: bob)
      expect(idea.mark_as_buying(carla)).to be(false)
    end

    it 'cancel_purchase returns truthy' do
      idea = idea_for(alice, alice, status: 'reserved', buyer: carla)
      expect(idea.cancel_purchase).to be_truthy
      expect(idea.reload.status).to eq('available')
    end
  end

  describe '#display_status_for / #hidden_status_for?' do
    it 'shows a reserved wish according to the viewer' do
      idea = idea_for(alice, alice, status: 'reserved', buyer: carla)
      expect(idea.display_status_for(carla)).to eq(:reserved_by_me)
      expect(idea.display_status_for(bob)).to eq(:reserved)
      expect(idea.display_status_for(alice)).to eq(:available)
      expect(idea.hidden_status_for?(alice)).to be(true)
      expect(idea.hidden_status_for?(bob)).to be(false)
    end

    it 'shows a bought wish' do
      idea = idea_for(alice, alice, status: 'bought', buyer: carla)
      expect(idea.display_status_for(alice)).to eq(:available)
      expect(idea.display_status_for(carla)).to eq(:bought)
    end

    it 'shows shared' do
      idea = idea_for(alice, alice, status: 'shared', buyer: carla)
      expect(idea.display_status_for(bob)).to eq(:shared)
    end

    it 'shows available' do
      expect(idea_for(alice, alice).display_status_for(bob)).to eq(:available)
    end

    it 'handles a managed recipient and her parent' do
      idea = idea_for(alice, lea, status: 'reserved', buyer: carla)
      expect(idea.display_status_for(alice)).to eq(:reserved)
      expect(idea.display_status_for(lea)).to eq(:available)
    end
  end

  describe 'on a record failing validation' do
    let(:outsider) { create(:user) }
    let(:idea) { idea_for(outsider, alice) }

    it 'still reserves, marks bought and cancels' do
      expect(idea).not_to be_valid
      idea.reserve!(carla)
      expect(idea.reload.status).to eq('reserved')
      idea.mark_bought!
      expect(idea.reload.status).to eq('bought')
      idea.cancel_reservation!
      expect(idea.reload).to have_attributes(status: 'available', buyer_id: nil)
    end
  end

  describe 'timestamps' do
    it 'leaves updated_at untouched on reserve, mark bought and cancel' do
      idea = idea_for(alice, alice)
      idea.update!(updated_at: 3.days.ago)
      before = idea.reload.updated_at

      idea.reserve!(carla)
      expect(idea.reload.updated_at).to eq(before)
      idea.mark_bought!
      expect(idea.reload.updated_at).to eq(before)
      idea.cancel_reservation!
      expect(idea.reload.updated_at).to eq(before)
    end
  end
end
