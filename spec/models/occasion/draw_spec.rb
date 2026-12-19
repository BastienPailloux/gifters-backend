# frozen_string_literal: true

require 'rails_helper'

# Tirage au sort (Secret Santa) d'une occasion (GIF-12).
RSpec.describe Occasion::Draw do
  include ActiveJob::TestHelper

  let(:circle) { create(:group) }
  let(:alice) { create(:user, name: 'Alice') }
  let(:bob) { create(:user, name: 'Bob') }
  let(:claire) { create(:user, name: 'Claire') }
  let(:marc) { create(:user, name: 'Marc') }
  let(:members) { [alice, bob, claire, marc] }
  let(:occasion) { create(:occasion, group: circle, secret_santa: true, budget: 40) }

  before { members.each { |u| create(:membership, user: u, group: circle) } }

  def pairs
    occasion.secret_santa_assignments.reload.to_h { |a| [a.giver_id, a.receiver_id] }
  end

  describe 'validation' do
    it 'refuses a draw on a birthday or a wedding (gifts go to one person)' do
      wedding = build(:occasion, :wedding, group: circle, secret_santa: true)
      expect(wedding).not_to be_valid
      expect(wedding.errors[:secret_santa]).to be_present
    end

    it 'accepts it for Christmas and other occasions' do
      expect(build(:occasion, group: circle, kind: 'other', secret_santa: true)).to be_valid
    end
  end

  describe '#past?' do
    it 'is past from the day after the occasion' do
      occasion.update!(date: Date.current)
      expect(occasion).not_to be_past
      travel_to(Date.current + 1) { expect(occasion).to be_past }
    end
  end

  describe '#draw!' do
    it 'gives each participant a target among the other participants' do
      occasion.draw!

      expect(pairs.keys).to match_array(members.map(&:id))
      expect(pairs.values).to match_array(members.map(&:id))
      expect(pairs).to(be_none { |giver, receiver| giver == receiver })
      expect(occasion.reload).to be_drawn
    end

    it 'only draws among the selected participants' do
      [alice, bob, claire].each { |u| occasion.occasion_participants.create!(user: u) }
      occasion.draw!

      expect(pairs.keys).to contain_exactly(alice.id, bob.id, claire.id)
    end

    it 'respects the exclusions (a couple never draws each other)' do
      occasion.configure_secret_santa!(exclusions: [[alice.id, bob.id]])
      20.times do
        occasion.draw!
        expect(pairs[alice.id]).not_to eq bob.id
        expect(pairs[bob.id]).not_to eq alice.id
      end
    end

    it 'never pairs a parent with their managed child' do
      lea = create(:managed_user, name: 'Léa', parent: alice)
      create(:membership, user: lea, group: circle)
      20.times do
        occasion.draw!
        expect(pairs[alice.id]).not_to eq lea.id
        expect(pairs[lea.id]).not_to eq alice.id
      end
    end

    it 'fails clearly when the exclusions leave no possible draw (3 people, one couple)' do
      [alice, bob, claire].each { |u| occasion.occasion_participants.create!(user: u) }
      occasion.configure_secret_santa!(exclusions: [[alice.id, bob.id]])

      expect { occasion.draw! }.to raise_error(Occasion::Draw::Error) { |e|
        expect(e.key).to eq :impossible
        expect(e.message).to eq I18n.t('occasions.secret_santa.errors.impossible')
      }
      expect(occasion.reload).not_to be_drawn
    end

    it 'refuses a draw whose result could be deduced from the settings' do
      # Alice, ses deux enfants gérés et Bob : un seul tirage possible, l'admin saurait tout.
      kids = %w[Léa Tom].map { |name| create(:managed_user, name: name, parent: alice) }
      kids.each { |kid| create(:membership, user: kid, group: circle) }
      occasion.configure_secret_santa!(participant_ids: [alice.id, bob.id, *kids.map(&:id)])

      expect { occasion.draw! }.to raise_error(Occasion::Draw::Error) { |e| expect(e.key).to eq :predictable }
      expect(occasion.reload).not_to be_drawn
    end

    it 'refuses with fewer than 3 participants' do
      [alice, bob].each { |u| occasion.occasion_participants.create!(user: u) }
      expect { occasion.draw! }.to raise_error(Occasion::Draw::Error) { |e| expect(e.key).to eq :not_enough_participants }
    end

    it 'refuses when the draw is not enabled' do
      occasion.update!(secret_santa: false)
      expect { occasion.draw! }.to raise_error(Occasion::Draw::Error) { |e| expect(e.key).to eq :disabled }
    end

    it 'refuses once the occasion is past, and keeps the previous draw' do
      occasion.draw!
      before = pairs
      travel_to(occasion.date + 1)

      expect { occasion.draw! }.to raise_error(Occasion::Draw::Error) { |e| expect(e.key).to eq :past }
      expect(pairs).to eq before
    end

    it 'replaces the previous draw when redone' do
      occasion.draw!
      first_ids = occasion.secret_santa_assignments.pluck(:id)
      occasion.draw!

      expect(occasion.secret_santa_assignments.reload.pluck(:id)).not_to include(*first_ids)
      expect(pairs.size).to eq 4
    end

    describe 'notification' do
      it 'e-mails every participant, and the parent instead of a managed child' do
        lea = create(:managed_user, name: 'Léa', parent: alice)
        create(:membership, user: lea, group: circle)

        expect { occasion.draw! }
          .to have_enqueued_mail(SecretSantaMailer, :drawn).exactly(4).times
          .and(have_enqueued_mail(SecretSantaMailer, :drawn).with(occasion, alice, redraw: false))
      end

      it 'says it is a new draw when redone' do
        occasion.draw!
        expect { occasion.draw! }.to have_enqueued_mail(SecretSantaMailer, :drawn).with(occasion, bob, redraw: true)
      end

      it 'publishes occasion.secret_santa_drawn for the future notifier (GIF-16)' do
        events = []
        callback = ->(*, payload) { events << payload }
        ActiveSupport::Notifications.subscribed(callback, 'occasion.secret_santa_drawn') { occasion.draw! }

        expect(events).to eq [{ occasion: occasion, redraw: false }]
      end

      it 'sends nothing when the draw fails' do
        occasion.update!(secret_santa: false)
        expect { occasion.draw! rescue nil }.not_to have_enqueued_mail(SecretSantaMailer, :drawn) # rubocop:disable Style/RescueModifier
      end
    end
  end

  describe '#secret_santa_assignments_for' do
    it 'shows only the viewer’s own target' do
      occasion.draw!
      mine = occasion.secret_santa_assignments_for(alice)

      expect(mine.map(&:giver)).to eq [alice]
    end

    it 'also shows the targets of the viewer’s managed children' do
      lea = create(:managed_user, name: 'Léa', parent: alice)
      create(:membership, user: lea, group: circle)
      occasion.draw!

      expect(occasion.secret_santa_assignments_for(alice).map(&:giver)).to contain_exactly(alice, lea)
    end

    it 'shows nothing to a circle admin who does not take part' do
      admin = create(:user)
      create(:membership, :admin, user: admin, group: circle)
      [alice, bob, claire].each { |u| occasion.occasion_participants.create!(user: u) }
      occasion.draw!

      expect(occasion.secret_santa_assignments_for(admin)).to be_empty
      expect(occasion).to be_drawn
    end
  end

  describe '#configure_secret_santa!' do
    it 'sets the draw, the common budget, the participants and the exclusions' do
      occasion.update!(secret_santa: false, budget: nil)
      occasion.configure_secret_santa!(enabled: true, budget: 25, participant_ids: [alice.id, bob.id, claire.id],
                                       exclusions: [[bob.id, alice.id]])

      occasion.reload
      expect(occasion).to have_attributes(secret_santa: true, budget: 25)
      expect(occasion.participants).to contain_exactly(alice, bob, claire)
      expect(occasion.secret_santa_exclusions.map { |e| [e.user_id, e.excluded_user_id] })
        .to eq [[alice.id, bob.id].sort]
    end

    it 'cancels the draw when the participants change' do
      occasion.draw!
      occasion.configure_secret_santa!(participant_ids: [alice.id, bob.id, claire.id])

      expect(occasion.reload).not_to be_drawn
      expect(occasion.secret_santa_assignments).to be_empty
    end

    it 'cancels the draw when the selection is cleared or the exclusions removed' do
      members.each { |u| occasion.occasion_participants.create!(user: u) }
      occasion.configure_secret_santa!(exclusions: [[alice.id, bob.id]])
      occasion.draw!
      occasion.configure_secret_santa!(participant_ids: [])
      expect(occasion.reload).not_to be_drawn

      occasion.draw!
      occasion.configure_secret_santa!(exclusions: [])
      expect(occasion.reload).not_to be_drawn
    end

    it 'cancels the draw when the exclusions change' do
      occasion.draw!
      occasion.configure_secret_santa!(exclusions: [[alice.id, bob.id]])
      expect(occasion.reload).not_to be_drawn
    end

    it 'keeps the draw when only the budget changes' do
      occasion.draw!
      occasion.configure_secret_santa!(budget: 50)
      expect(occasion.reload).to be_drawn
    end

    it 'cancels the draw when it is disabled' do
      occasion.draw!
      occasion.configure_secret_santa!(enabled: false)
      expect(occasion.reload).not_to be_drawn
      expect(occasion.secret_santa_assignments).to be_empty
    end

    it 'refuses an exclusion with someone outside the circle, and changes nothing' do
      stranger = create(:user)
      expect { occasion.configure_secret_santa!(budget: 10, exclusions: [[alice.id, stranger.id]]) }
        .to raise_error(ActiveRecord::RecordInvalid)
      expect(occasion.reload.budget).to eq 40
    end

    it 'allows only one exclusion per person (otherwise the admin could force the pairs)' do
      expect { occasion.configure_secret_santa!(exclusions: [[alice.id, bob.id], [alice.id, claire.id]]) }
        .to raise_error(ActiveRecord::RecordInvalid) { |e| expect(e.record.errors[:secret_santa_exclusions]).to be_present }
      expect(occasion.secret_santa_exclusions.reload).to be_empty
    end

    it 'accepts one exclusion each for two couples' do
      occasion.configure_secret_santa!(exclusions: [[alice.id, bob.id], [claire.id, marc.id]])
      expect(occasion.secret_santa_exclusions.reload.size).to eq 2
    end

    context 'once the occasion is past' do
      before do
        occasion.draw!
        travel_to(occasion.date + 1)
      end

      it 'refuses a change that would cancel the draw (it could not be redone)' do
        expect { occasion.configure_secret_santa!(participant_ids: [alice.id, bob.id, claire.id]) }
          .to raise_error(Occasion::Draw::Error) { |e| expect(e.key).to eq :past }
        expect { occasion.configure_secret_santa!(enabled: false) }.to raise_error(Occasion::Draw::Error)
        expect(occasion.reload).to be_drawn
        expect(occasion.participants.count).to eq 4
      end

      it 'still accepts a change that keeps the draw' do
        occasion.configure_secret_santa!(budget: 50)
        expect(occasion.reload).to have_attributes(budget: 50, drawn?: true)
      end
    end

    it 'refuses an exclusion of someone with themselves' do
      expect { occasion.configure_secret_santa!(exclusions: [[alice.id, alice.id]]) }
        .to raise_error(ActiveRecord::RecordInvalid)
    end
  end

  describe 'leaving the circle' do
    it 'locks the occasion before checking its draw (no draw in progress can be missed)' do
      occasion.draw!
      queries = []
      callback = ->(*, payload) { queries << payload[:sql] }
      ActiveSupport::Notifications.subscribed(callback, 'sql.active_record') do
        Membership.find_by(user: marc, group: circle).destroy!
      end

      expect(queries).to include(a_string_matching(/FROM "occasions".*FOR UPDATE/m))
    end

    it 'keeps the draw of a past occasion' do
      occasion.draw!
      travel_to(occasion.date + 1)
      Membership.find_by(user: marc, group: circle).destroy!

      expect(occasion.reload).to be_drawn
    end

    it 'removes the exclusions of the member' do
      occasion.configure_secret_santa!(exclusions: [[claire.id, marc.id], [alice.id, bob.id]])
      Membership.find_by(user: marc, group: circle).destroy!

      expect(occasion.secret_santa_exclusions.reload.map(&:pair)).to eq [[alice.id, bob.id].sort]
    end

    it 'keeps the member’s exclusions in their other circles' do
      other_circle = create(:group)
      [alice, bob, marc].each { |u| create(:membership, user: u, group: other_circle) }
      elsewhere = create(:occasion, group: other_circle, secret_santa: true)
      elsewhere.configure_secret_santa!(exclusions: [[bob.id, marc.id]])

      Membership.find_by(user: marc, group: circle).destroy!

      expect(elsewhere.secret_santa_exclusions.reload.map(&:pair)).to eq [[bob.id, marc.id].sort]
    end

    it 'cancels the draw the member was part of' do
      occasion.draw!
      Membership.find_by(user: marc, group: circle).destroy!

      expect(occasion.reload).not_to be_drawn
      expect(occasion.secret_santa_assignments).to be_empty
    end
  end
end
