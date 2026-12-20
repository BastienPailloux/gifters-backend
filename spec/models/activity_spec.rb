# frozen_string_literal: true

require 'rails_helper'

# Journal « Dans tes cercles » (GIF-15) : qui écrit quoi, et ce que chacun a le droit de voir.
RSpec.describe Activity do
  let(:circle) { create(:group, name: 'Les copains de Toulouse') }
  let(:claire) { create(:user, name: 'Claire') }
  let(:marc) { create(:user, name: 'Marc') }
  let(:sophie) { create(:user, name: 'Sophie') }
  let(:paul) { create(:user, name: 'Paul') }
  let(:outsider) { create(:user, name: 'Hors cercle') }

  before do
    [claire, marc, sophie, paul].each { |u| create(:membership, user: u, group: circle) }
    described_class.delete_all # arrivées dans le cercle de la mise en place
  end

  def gift_for(creator, recipients, **attributes)
    idea = build(:gift_idea, created_by: creator, recipients: Array(recipients), **attributes)
    idea.save!(validate: false)
    idea
  end

  def shared_gift_for(recipient, organizer:, goal: 100)
    gift_for(paul, recipient, price: goal, group_gift_allowed: true).tap { |gift| gift.start_group_gift!(organizer) }
  end

  describe 'validations' do
    it 'accepts only known verbs' do
      activity = described_class.new(actor: claire, verb: 'hacked', subject: circle)

      expect(activity).not_to be_valid
      expect(activity.errors[:verb]).to be_present
    end
  end

  describe 'écriture par les actions existantes' do
    it 'records a wish added by its recipient, in the circle of its occasion' do
      christmas = create(:occasion, group: circle, title: 'Noël')

      wish = gift_for(claire, claire, occasion: christmas)

      expect(described_class.where(verb: 'wish_added'))
        .to contain_exactly(have_attributes(actor: claire, subject: wish, group: circle))
    end

    it 'records a wish added by a parent for a managed child' do
      lea = create(:managed_user, name: 'Léa', parent: claire)

      wish = gift_for(claire, lea)

      expect(described_class.find_by(verb: 'wish_added')).to have_attributes(actor: claire, subject: wish, group: nil)
    end

    it 'records nothing for a secret idea' do
      gift_for(marc, claire)

      expect(described_class.where(verb: 'wish_added')).to be_empty
    end

    it 'records a participation in a group gift, once per person' do
      gift = shared_gift_for(claire, organizer: marc)

      gift.contribute!(sophie, 20)
      gift.contribute!(sophie, 30)

      expect(described_class.where(verb: 'group_gift_joined'))
        .to contain_exactly(have_attributes(actor: sophie, subject: gift))
    end

    it 'records a participation only once when someone withdraws and comes back' do
      gift = shared_gift_for(claire, organizer: marc)

      gift.contribute!(sophie, 20)
      gift.withdraw!(sophie)
      gift.contribute!(sophie, 10)

      expect(described_class.where(verb: 'group_gift_joined', actor: sophie).count).to eq(1)
    end

    it 'records the organizer who starts a group gift with a share' do
      gift = gift_for(paul, claire, price: 100)

      gift.start_group_gift!(marc, amount: 40)

      expect(described_class.where(verb: 'group_gift_joined'))
        .to contain_exactly(have_attributes(actor: marc, subject: gift))
    end

    it 'records a member joining a circle' do
      membership = create(:membership, user: outsider, group: circle)

      expect(described_class.find_by(verb: 'member_joined'))
        .to have_attributes(actor: outsider, subject: membership, group: circle)
    end

    it 'records nothing for the founder of a circle' do
      new_circle = create(:group)

      create(:membership, :admin, user: claire, group: new_circle, founder: true)

      expect(described_class.where(group: new_circle)).to be_empty
    end

    # Le créateur n'est pas déduit de l'ordre des adhésions : si la sienne a échoué, le premier
    # invité arrive quand même.
    it 'records the first member of a circle when they are not its founder' do
      new_circle = create(:group)

      create(:membership, user: claire, group: new_circle)

      expect(described_class.where(group: new_circle, verb: 'member_joined')).to exist
    end

    it 'records a member joining through an invitation' do
      invitation = create(:invitation, group: circle, created_by: claire)

      Invitations::InvitationAcceptanceService.new.call(invitation: invitation, current_user: outsider,
                                                        user_ids: [outsider.id])

      expect(described_class.where(verb: 'member_joined', actor: outsider, group: circle)).to exist
    end

    it 'forgets the activities of a deleted gift or a membership that ended' do
      wish = gift_for(claire, claire)
      membership = create(:membership, user: outsider, group: circle)

      wish.destroy
      membership.destroy

      expect(described_class.where(verb: %w[wish_added member_joined])).to be_empty
    end
  end

  describe '.visible_to' do
    it 'never shows its own actions to the actor' do
      gift_for(claire, claire)

      expect(described_class.visible_to(claire)).to be_empty
      expect(described_class.visible_to(marc).map(&:actor)).to eq([claire])
    end

    it 'shows a wish only to people who can see it' do
      gift_for(claire, claire)

      expect(described_class.visible_to(outsider)).to be_empty
    end

    it 'shows a member joining only to the members of that circle' do
      create(:membership, user: outsider, group: circle)
      other_circle = create(:group).tap { |g| create(:membership, user: marc, group: g) }
      newcomer = create(:user)
      create(:membership, user: newcomer, group: other_circle)

      expect(described_class.visible_to(sophie).map(&:actor)).to contain_exactly(outsider)
      expect(described_class.visible_to(marc).map(&:actor)).to contain_exactly(outsider, newcomer)
    end

    it 'hides a participation once it is withdrawn' do
      gift = shared_gift_for(claire, organizer: marc)
      gift.contribute!(sophie, 20)

      gift.withdraw!(sophie)

      expect(described_class.visible_to(paul)).to be_empty
    end

    it 'hides a participation in a bought gift from people outside the pot' do
      gift = shared_gift_for(claire, organizer: marc, goal: 20)
      gift.contribute!(sophie, 20)

      gift.mark_bought!(by: marc)

      expect(described_class.visible_to(marc).map(&:actor)).to contain_exactly(sophie)
      expect(described_class.visible_to(outsider)).to be_empty
    end

    # Critère d'acceptation de GIF-15 : rien ne fuit un cadeau vers son destinataire.
    context 'quand le spectateur est destinataire du cadeau' do
      it 'hides a participation in a group gift for them' do
        gift = shared_gift_for(claire, organizer: marc)
        gift.contribute!(sophie, 20)

        expect(described_class.visible_to(claire)).to be_empty
        expect(described_class.visible_to(paul).map(&:actor)).to contain_exactly(sophie)
      end

      it 'hides a participation in a group gift for several recipients from each of them' do
        gift = shared_gift_for([claire, paul], organizer: marc)
        gift.contribute!(sophie, 20)

        expect(described_class.visible_to(claire)).to be_empty
        expect(described_class.visible_to(paul)).to be_empty
      end

      it 'hides a participation from the parent of a managed recipient' do
        lea = create(:managed_user, name: 'Léa', parent: claire)
        create(:membership, user: lea, group: circle)
        gift = shared_gift_for(lea, organizer: marc)
        gift.contribute!(sophie, 20)

        expect(described_class.visible_to(claire).where(verb: 'group_gift_joined')).to be_empty
        expect(described_class.visible_to(paul).where(verb: 'group_gift_joined')).to exist
      end

      it 'hides the wish of a co-recipient' do
        gift_for(paul, [paul, claire])

        expect(described_class.visible_to(claire)).to be_empty
        expect(described_class.visible_to(marc).map(&:actor)).to contain_exactly(paul)
      end

      it 'hides a wish that became a secret idea for them' do
        wish = gift_for(paul, paul)
        wish.gift_recipients.destroy_all
        wish.recipients << claire

        expect(described_class.visible_to(claire)).to be_empty
        expect(described_class.visible_to(marc)).to be_empty
      end

      it 'shows nothing whatever the verb, status or number of recipients' do
        %w[available reserved shared].each do |status|
          gift = gift_for(paul, paul, status: status, buyer: (marc unless status == 'available'))
          gift.recipients << claire
          Contribution.create!(gift_idea: gift, user: sophie, amount: 10)
        end

        expect(described_class.visible_to(claire).where(subject_type: 'GiftIdea')).to be_empty
      end
    end
  end
end
