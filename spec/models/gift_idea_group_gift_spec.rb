# frozen_string_literal: true

require 'rails_helper'

# Cadeau à plusieurs : objectif, participations, organisateur (GIF-10).
RSpec.describe GiftIdea, 'cadeau à plusieurs' do
  let(:circle) { create(:group) }
  let(:alice) { create(:user, name: 'Alice') }
  let(:lea) { create(:managed_user, name: 'Léa', parent: alice) }
  let(:bob) { create(:user, name: 'Bob') }
  let(:claire) { create(:user, name: 'Claire') }
  let(:marc) { create(:user, name: 'Marc') }

  before do
    [alice, lea, bob, claire, marc].each { |u| create(:membership, user: u, group: circle) }
  end

  def idea_for(creator, recipients, **attrs)
    idea = build(:gift_idea, { created_by: creator, recipients: Array(recipients), price: 120 }.merge(attrs))
    idea.save!(validate: false)
    idea
  end

  # Souhait de Léa (géré par Alice), ok pour un cadeau à plusieurs.
  let(:wish) { idea_for(alice, lea, group_gift_allowed: true) }

  describe '#start_group_gift!' do
    it 'makes the gift shared, with an organizer and the price as default goal' do
      wish.start_group_gift!(claire)

      expect(wish.reload).to have_attributes(status: 'shared', organizer: claire, goal_amount: 120)
      expect(wish.contributions).to be_empty
    end

    it 'accepts an explicit goal and an initial share of the organizer' do
      wish.start_group_gift!(claire, goal: 100, amount: 40)

      expect(wish.reload.goal_amount).to eq 100
      expect(wish.share_of(claire)).to eq 40
    end

    it 'requires a positive goal (no price, no goal)' do
      idea = idea_for(bob, claire, price: nil)
      expect { idea.start_group_gift!(marc) }.to raise_error(GiftIdea::GroupGiftError)
      expect(idea.reload.status).to eq 'available'
    end

    it 'refuses a wish whose recipient did not allow a group gift' do
      idea = idea_for(alice, lea, group_gift_allowed: false)
      expect { idea.start_group_gift!(claire) }.to raise_error(GiftIdea::GroupGiftError)
    end

    it 'allows any secret idea (the recipient does not know about it)' do
      idea = idea_for(bob, claire, group_gift_allowed: false)
      idea.start_group_gift!(marc)
      expect(idea.reload.status).to eq 'shared'
    end

    it 'refuses a gift already reserved or bought' do
      %w[reserved bought].each do |status|
        idea = idea_for(alice, lea, group_gift_allowed: true, status: status, buyer: bob)
        expect { idea.start_group_gift!(claire) }.to raise_error(GiftIdea::InvalidTransition)
      end
    end

    it 'turns a reservation of the organizer into a group gift' do
      idea = idea_for(alice, lea, group_gift_allowed: true, status: 'reserved', buyer: claire)
      idea.start_group_gift!(claire)
      expect(idea.reload).to have_attributes(status: 'shared', organizer: claire)
    end

    it 'refuses an initial share above the goal' do
      expect { wish.start_group_gift!(claire, amount: 150) }.to raise_error(GiftIdea::GoalExceeded)
      expect(wish.reload.status).to eq 'available'
    end
  end

  context 'with a group gift of 120 € organized by Claire' do
    before do
      wish.start_group_gift!(claire, amount: 50)
      wish.contribute!(marc, 40)
    end

    describe 'amounts' do
      it 'sums collected amounts and the rest to fund' do
        expect(wish.collected_amount).to eq 90
        expect(wish.remaining_amount).to eq 30
        expect(wish).not_to be_funded
      end

      it 'gives the share of each person, zero for a non participant' do
        expect(wish.share_of(marc)).to eq 40
        expect(wish.share_of(bob)).to eq 0
      end

      it 'lists what each participant owes the organizer' do
        expect(wish.owed_to_organizer.map { |c| [c.user, c.amount] }).to eq [[marc, 40]]
      end
    end

    describe '#contribute!' do
      it 'adds a participant' do
        wish.contribute!(bob, 20)
        expect(wish.share_of(bob)).to eq 20
        expect(wish.participants).to contain_exactly(claire, marc, bob)
      end

      it 'updates the share of a participant (unique per person)' do
        wish.contribute!(marc, 10)
        expect(wish.contributions.where(user: marc).count).to eq 1
        expect(wish.share_of(marc)).to eq 10
      end

      it 'refuses to go over the goal, keeping the previous share' do
        expect { wish.contribute!(bob, 31) }.to raise_error(GiftIdea::GoalExceeded) { |e|
          expect(e.remaining).to eq 30
        }
        expect(wish.share_of(bob)).to eq 0
      end

      it 'counts the current share of the person when updating it' do
        wish.contribute!(marc, 70)
        expect(wish).to be_funded
      end

      it 'refuses a zero or negative amount' do
        expect { wish.contribute!(bob, 0) }.to raise_error(ActiveRecord::RecordInvalid)
      end

      it 'refuses a recipient' do
        expect { wish.contribute!(lea, 10) }.to raise_error(GiftIdea::GroupGiftError)
      end

      it 'refuses the parent of a managed recipient' do
        expect { wish.contribute!(alice, 10) }.to raise_error(GiftIdea::GroupGiftError)
      end

      it 'refuses when the gift is not a group gift' do
        idea = idea_for(bob, claire)
        expect { idea.contribute!(marc, 10) }.to raise_error(GiftIdea::InvalidTransition)
      end

      it 'checks the goal against concurrent contributions (fresh total)' do
        stale = GiftIdea.find(wish.id)
        wish.contribute!(bob, 30)
        expect { stale.contribute!(create_member, 1) }.to raise_error(GiftIdea::GoalExceeded)
      end

      def create_member
        create(:user).tap { |u| create(:membership, user: u, group: circle) }
      end
    end

    describe '#complete!' do
      it 'sets the share of the person to fund exactly the rest' do
        wish.complete!(bob)
        expect(wish.share_of(bob)).to eq 30
        expect(wish).to be_funded
      end

      it 'adds the rest to an existing share' do
        wish.complete!(marc)
        expect(wish.share_of(marc)).to eq 70
      end

      it 'refuses when already funded' do
        wish.complete!(bob)
        expect { wish.complete!(marc) }.to raise_error(GiftIdea::GroupGiftError)
      end
    end

    describe '#withdraw!' do
      it 'removes the share of the participant' do
        wish.withdraw!(marc)
        expect(wish.participants).to eq [claire]
        expect(wish.remaining_amount).to eq 70
      end

      it 'keeps the organizer when he withdraws his own share' do
        wish.withdraw!(claire)
        expect(wish.reload).to have_attributes(status: 'shared', organizer: claire)
      end
    end

    describe '#change_organizer!' do
      it 'hands the organization over to another person' do
        wish.change_organizer!(marc)
        expect(wish.reload.organizer).to eq marc
      end

      it 'refuses a recipient or a parent of a managed recipient' do
        [lea, alice].each do |user|
          expect { wish.change_organizer!(user) }.to raise_error(GiftIdea::GroupGiftError)
        end
      end

      it 'refuses someone who cannot see the gift' do
        outsider = create(:user)
        expect { wish.change_organizer!(outsider) }.to raise_error(GiftIdea::GroupGiftError)
      end
    end

    describe 'buying or cancelling as organizer (by:)' do
      before { wish.complete!(bob) }

      it 'refuses an organizer who handed over meanwhile (checked under lock)' do
        stale = GiftIdea.find(wish.id)
        other_stale = GiftIdea.find(wish.id)
        wish.change_organizer!(marc)

        expect { stale.mark_bought!(by: claire) }.to raise_error(GiftIdea::GroupGiftError)
        expect { other_stale.cancel_reservation!(by: claire) }.to raise_error(GiftIdea::GroupGiftError)
        expect(wish.reload).to have_attributes(status: 'shared', organizer: marc)
        expect(wish.collected_amount).to eq 120
      end

      it 'lets the current organizer buy or cancel' do
        wish.mark_bought!(by: claire)
        expect(wish.reload.status).to eq 'bought'
      end
    end

    describe 'acting as organizer (by:)' do
      it 'refuses an organizer who handed over meanwhile (checked under lock)' do
        stale = GiftIdea.find(wish.id)
        wish.change_organizer!(marc)

        expect { stale.update_goal!(150, by: claire) }.to raise_error(GiftIdea::GroupGiftError)
        expect { stale.change_organizer!(bob, by: claire) }.to raise_error(GiftIdea::GroupGiftError)
        expect(wish.reload).to have_attributes(goal_amount: 120, organizer: marc)
      end

      it 'lets the current organizer act' do
        wish.update_goal!(150, by: claire)
        expect(wish.reload.goal_amount).to eq 150
      end
    end

    describe '#update_goal!' do
      it 'changes the goal' do
        wish.update_goal!(150)
        expect(wish.reload.remaining_amount).to eq 60
      end

      it 'refuses a goal below what is already promised, never with a negative rest' do
        expect { wish.update_goal!(80) }.to raise_error(GiftIdea::GroupGiftError) { |e|
          expect(e).not_to be_a(GiftIdea::GoalExceeded)
        }
        expect(wish.reload.goal_amount).to eq 120
      end
    end

    describe 'leaving the group gift' do
      it 'removes the contributions when the organizer cancels' do
        wish.cancel_reservation!
        expect(wish.reload).to have_attributes(status: 'available', buyer_id: nil, goal_amount: nil)
        expect(Contribution.where(gift_idea: wish)).to be_empty
      end

      it 'keeps the contributions once bought, for the record of who owes what' do
        wish.complete!(bob)
        wish.mark_bought!
        expect(wish.reload).to have_attributes(status: 'bought', organizer: claire)
        expect(wish.collected_amount).to eq 120
      end

      it 'removes them when a bought group gift is cancelled' do
        wish.complete!(bob)
        wish.mark_bought!
        wish.cancel_reservation!
        expect(Contribution.where(gift_idea: wish)).to be_empty
      end
    end

    describe '#mark_bought!' do
      it 'refuses an unfunded group gift, even on a stale record' do
        stale = GiftIdea.find(wish.id)
        wish.complete!(bob)
        wish.withdraw!(bob)
        stale.status = 'shared'

        expect { stale.mark_bought! }.to raise_error(GiftIdea::GroupGiftError)
        expect(wish.reload.status).to eq 'shared'
      end
    end

    describe 'organizer leaving the circle' do
      it 'hands the organization over to the first remaining participant and drops his share' do
        claire.memberships.find_by(group: circle).destroy

        expect(wish.reload).to have_attributes(status: 'shared', organizer: marc)
        expect(wish.participants).to eq [marc]
      end

      it 'cancels the group gift when nobody is left to organize it' do
        wish.withdraw!(marc)
        claire.memberships.find_by(group: circle).destroy

        expect(wish.reload).to have_attributes(status: 'available', buyer_id: nil)
        expect(wish.contributions).to be_empty
      end

      it 'only drops the share of a participant who leaves' do
        marc.memberships.find_by(group: circle).destroy

        expect(wish.reload).to have_attributes(status: 'shared', organizer: claire)
        expect(wish.participants).to eq [claire]
      end

      it 'keeps everything when the participant still sees the gift through another circle' do
        other = create(:group)
        [marc, lea].each { |u| create(:membership, user: u, group: other) }
        marc.memberships.find_by(group: circle).destroy

        expect(wish.reload.participants).to contain_exactly(claire, marc)
      end

      it 'does not touch a bought gift' do
        wish.complete!(bob)
        wish.mark_bought!
        claire.memberships.find_by(group: circle).destroy

        expect(wish.reload).to have_attributes(status: 'bought', organizer: claire)
        expect(wish.collected_amount).to eq 120
      end

      it 'skips a gift that stopped being shared meanwhile, without aborting the departure' do
        allow_any_instance_of(GiftIdea).to receive(:lock!) do |gift|
          GiftIdea.where(id: gift.id).update_all(status: 'bought') # rubocop:disable Rails/SkipsModelValidations
          gift.reload
        end

        expect { claire.memberships.find_by(group: circle).destroy }.not_to raise_error
        expect(claire.memberships.where(group: circle)).to be_empty
      end

      it 'hands over even when the organizer is the creator of the idea (who still sees it)' do
        secret = idea_for(claire, bob, group_gift_allowed: false)
        secret.start_group_gift!(claire, amount: 10)
        secret.contribute!(marc, 20)
        claire.memberships.find_by(group: circle).destroy

        expect(secret.reload).to have_attributes(status: 'shared', organizer: marc)
      end

      it 'also hands over when the organizer account is deleted' do
        claire.destroy
        expect(wish.reload.organizer).to eq marc
      end
    end

    describe 'visibility of the pot' do
      it 'is hidden from the recipient and from the parents of a managed recipient' do
        expect(wish.group_gift_hidden_for?(lea)).to be true
        expect(wish.group_gift_hidden_for?(alice)).to be true
        expect(wish.group_gift_hidden_for?(bob)).to be false
      end

      it 'keeps a bought group gift visible to its participants' do
        wish.complete!(bob)
        wish.mark_bought!

        [claire, marc, bob].each do |user|
          expect(wish.visible_to?(user)).to be true
          expect(GiftIdea.visible_to_user(user)).to include(wish)
        end
        expect(GiftIdea.visible_to_user(create(:user))).not_to include(wish)
      end
    end
  end
end
