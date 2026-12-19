# frozen_string_literal: true

require 'rails_helper'

# Qui voit la discussion d'un cadeau (GIF-11) : qui voit le cadeau, jamais le destinataire
# ni les parents d'un destinataire géré.
RSpec.describe GiftIdea, 'discussion' do
  let(:circle) { create(:group) }
  let(:alice) { create(:user, name: 'Alice') }
  let(:lea) { create(:managed_user, name: 'Léa', parent: alice) }
  let(:bob) { create(:user, name: 'Bob') }
  let(:paul) { create(:user, name: 'Paul') }
  let(:outsider) { create(:user) }

  before { [alice, lea, bob, paul].each { |user| create(:membership, user: user, group: circle) } }

  def idea_for(creator, recipients, **attrs)
    idea = build(:gift_idea, created_by: creator, recipients: recipients, **attrs)
    idea.save!(validate: false)
    idea
  end

  describe '#discussion_visible_to?' do
    it 'is visible to the creator and the members who see the gift' do
      idea = idea_for(bob, [paul])
      [bob, alice].each { |user| expect(idea.discussion_visible_to?(user)).to be(true) }
    end

    it 'is never visible to the recipient, even on their own wish' do
      wish = idea_for(paul, [paul])
      expect(wish.discussion_visible_to?(paul)).to be(false)
      expect(wish.discussion_visible_to?(bob)).to be(true)
    end

    it 'is never visible to the parents of a managed recipient' do
      wish = idea_for(alice, [lea])
      expect(wish.discussion_visible_to?(alice)).to be(false)
      expect(wish.discussion_visible_to?(lea)).to be(false)
      expect(wish.discussion_visible_to?(bob)).to be(true)
    end

    it 'is not visible to someone who does not see the gift' do
      expect(idea_for(bob, [paul]).discussion_visible_to?(outsider)).to be(false)
    end

    it 'follows the gift visibility once bought' do
      idea = idea_for(bob, [paul], status: 'bought', buyer: alice)
      expect(idea.discussion_visible_to?(alice)).to be(true)
      expect(idea.discussion_visible_to?(create(:user).tap { |u| create(:membership, user: u, group: circle) }))
        .to be(false)
    end
  end
end
