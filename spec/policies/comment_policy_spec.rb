# frozen_string_literal: true

require 'rails_helper'

# Droits sur la discussion d'un cadeau (GIF-11).
RSpec.describe CommentPolicy, type: :policy do
  subject { described_class }

  let(:circle) { create(:group) }
  let(:alice) { create(:user, name: 'Alice') }
  let(:lea) { create(:managed_user, name: 'Léa', parent: alice) }
  let(:bob) { create(:user, name: 'Bob') }
  let(:claire) { create(:user, name: 'Claire') }
  let(:outsider) { create(:user) }

  let(:wish) do
    idea = build(:gift_idea, created_by: alice, recipients: [lea])
    idea.save!(validate: false)
    idea
  end
  let(:comment) { wish.comments.create!(user: bob, body: 'Je prends la taille 4 ans') }

  before { [alice, lea, bob, claire].each { |user| create(:membership, user: user, group: circle) } }

  permissions :index?, :create? do
    it 'allows the members who see the gift' do
      [bob, claire].each { |user| expect(subject).to permit(user, wish.comments.new) }
    end

    it 'refuses the recipient, the parents of a managed recipient and outsiders' do
      [lea, alice, outsider].each { |user| expect(subject).not_to permit(user, wish.comments.new) }
    end
  end

  permissions :destroy? do
    it 'allows the author' do
      expect(subject).to permit(bob, comment)
    end

    it 'refuses the other members' do
      expect(subject).not_to permit(claire, comment)
    end

    it 'refuses the author once the discussion is hidden from them' do
      comment
      wish.recipients << bob
      expect(subject).not_to permit(bob, comment)
    end
  end
end
