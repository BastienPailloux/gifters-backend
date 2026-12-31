# frozen_string_literal: true

require 'rails_helper'

# Fil « Dans tes cercles » (GIF-15) : les activités visibles, regroupées sur une fenêtre de temps
# (« Claire a ajouté 3 souhaits pour Noël »).
RSpec.describe Activity::Feed do
  let(:circle) { create(:group, name: 'Les copains de Toulouse') }
  let(:claire) { create(:user, name: 'Claire') }
  let(:marc) { create(:user, name: 'Marc') }
  let(:viewer) { create(:user, name: 'Paul') }
  let(:christmas) { create(:occasion, group: circle, title: 'Noël') }

  before do
    [claire, marc, viewer].each { |u| create(:membership, user: u, group: circle) }
    Activity.delete_all # arrivées dans le cercle de la mise en place
  end

  def wish(creator, occasion: nil, at: Time.current, recipients: creator)
    travel_to(at) do
      build(:gift_idea, created_by: creator, recipients: Array(recipients), occasion: occasion)
        .tap { |idea| idea.save!(validate: false) }
    end
  end

  def entries(**options)
    described_class.new(viewer, **options).entries
  end

  it 'groups the wishes added by one person for one occasion within the window' do
    first = wish(claire, occasion: christmas, at: 5.hours.ago)
    wish(claire, occasion: christmas, at: 3.hours.ago)
    last = wish(claire, occasion: christmas, at: 2.hours.ago)

    expect(entries).to contain_exactly(
      have_attributes(verb: 'wish_added', actor: claire, occasion: christmas, count: 3,
                      at: last.created_at, subjects: include(first))
    )
  end

  it 'starts a new entry past the window' do
    wish(claire, occasion: christmas, at: 3.days.ago)
    wish(claire, occasion: christmas, at: 1.hour.ago)

    expect(entries.map(&:count)).to eq([1, 1])
  end

  it 'keeps apart the wishes of different people or occasions' do
    wish(claire, occasion: christmas, at: 2.hours.ago)
    wish(claire, at: 2.hours.ago)
    wish(marc, occasion: christmas, at: 1.hour.ago)

    expect(entries.map { |e| [e.actor, e.occasion, e.count] })
      .to contain_exactly([marc, christmas, 1], [claire, christmas, 1], [claire, nil, 1])
  end

  it 'counts only the wishes the viewer can see' do
    wish(claire, occasion: christmas, at: 2.hours.ago)
    wish(claire, occasion: christmas, at: 2.hours.ago, recipients: [claire, viewer])

    expect(entries).to contain_exactly(have_attributes(count: 1))
  end

  it 'lists the most recent first, without its own actions, up to the limit' do
    wish(viewer, at: 1.minute.ago)
    joined = travel_to(3.hours.ago) { create(:membership, user: create(:user, name: 'Sophie'), group: circle) }
    wish(marc, at: 1.hour.ago)
    wish(claire, at: 2.days.ago)

    expect(entries.map(&:actor)).to eq([marc, joined.user, claire])
    expect(entries(limit: 2).size).to eq(2)
  end

  it 'names the occasion only for a member of its circle, and groups the wishes as if it had none' do
    other_circle = create(:group).tap { |g| create(:membership, user: claire, group: g) }
    wedding = create(:occasion, :wedding, group: other_circle, title: 'Mariage secret')
    wish(claire, occasion: wedding, at: 2.hours.ago)
    wish(claire, at: 1.hour.ago)

    expect(entries).to contain_exactly(have_attributes(occasion: nil, count: 2))
  end

  it 'preloads what the sentence needs' do
    birthday = create(:occasion, :birthday, group: circle)
    wish(claire, occasion: birthday)

    entry = entries.find { |e| e.verb == 'wish_added' }
    expect(entry.occasion.association(:celebrated_user)).to be_loaded
  end

  it 'ignores activities older than the horizon' do
    wish(claire, at: (described_class::HORIZON + 1.day).ago)

    expect(entries).to be_empty
  end

  describe 'a window and some verbs (daily digest, GIF-16)' do
    it 'keeps only the activities created in the window' do
      wish(claire, at: 3.days.ago)
      recent = wish(claire, at: 2.hours.ago)

      found = entries(since: 1.day.ago, before: 1.hour.ago)

      expect(found.flat_map(&:subjects)).to eq([recent])
    end

    it 'excludes the end of the window (the next digest starts there)' do
      now = Time.current.change(usec: 0)
      wish(claire, at: now)

      expect(entries(since: now - 1.day, before: now)).to be_empty
      expect(entries(since: now, before: now + 1.hour)).not_to be_empty
    end

    it 'keeps only the given verbs' do
      wish(claire)
      create(:membership, user: create(:user), group: circle)

      expect(entries(verbs: %w[wish_added]).map(&:verb)).to eq(%w[wish_added])
    end
  end
end
