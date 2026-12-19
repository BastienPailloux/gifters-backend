# frozen_string_literal: true

require 'rails_helper'

RSpec.describe OccasionPolicy, type: :policy do
  subject { described_class }

  let(:group) { create(:group) }
  let(:admin) { create(:user) }
  let(:member) { create(:user) }
  let(:outsider) { create(:user) }
  let(:parent) { create(:user) }
  let(:child) { create(:managed_user, parent: parent) }
  let(:occasion) { create(:occasion, group: group) }

  before do
    create(:membership, :admin, user: admin, group: group)
    create(:membership, user: member, group: group)
  end

  permissions :show? do
    it 'lets members of the circle see the occasion' do
      expect(subject).to permit(admin, occasion)
      expect(subject).to permit(member, occasion)
    end

    it 'lets the parent of a member see the occasion' do
      create(:membership, user: child, group: group)
      expect(subject).to permit(parent, occasion)
    end

    it 'denies outsiders' do
      expect(subject).not_to permit(outsider, occasion)
    end
  end

  permissions :create?, :update?, :destroy? do
    it 'allows the circle admins' do
      expect(subject).to permit(admin, occasion)
    end

    it 'allows the parent of a managed admin' do
      create(:membership, :admin, user: child, group: group)
      expect(subject).to permit(parent, occasion)
    end

    it 'denies plain members and outsiders' do
      expect(subject).not_to permit(member, occasion)
      expect(subject).not_to permit(outsider, occasion)
    end
  end

  # Tirage au sort (GIF-12) : chacun voit l'état du tirage et sa cible, l'admin le règle et le lance.
  permissions :show_secret_santa? do
    it 'lets members and parents of members see the draw' do
      create(:membership, user: child, group: group)
      expect(subject).to permit(member, occasion)
      expect(subject).to permit(parent, occasion)
      expect(subject).not_to permit(outsider, occasion)
    end
  end

  permissions :configure_secret_santa?, :draw? do
    it 'allows the circle admins (and the parent of a managed admin) only' do
      create(:membership, :admin, user: child, group: group)
      expect(subject).to permit(admin, occasion)
      expect(subject).to permit(parent, occasion)
      expect(subject).not_to permit(member, occasion)
      expect(subject).not_to permit(outsider, occasion)
    end
  end

  permissions :create? do
    it 'denies an occasion without circle instead of raising' do
      expect(subject).not_to permit(admin, Occasion)
      expect(subject).not_to permit(admin, Occasion.new)
    end
  end

  permissions :destroy? do
    it 'forbids deleting an automatic birthday, which would come back' do
      birthday = create(:occasion, :birthday, group: group, auto_generated: true)
      expect(subject).not_to permit(admin, birthday)
    end
  end

  describe 'Scope' do
    it 'returns the occasions of the circles of the user and of their children' do
      mine = occasion
      child_group = create(:group)
      create(:membership, user: child, group: child_group)
      childs = create(:occasion, group: child_group)
      create(:occasion, group: create(:group))

      expect(OccasionPolicy::Scope.new(member, Occasion).resolve).to contain_exactly(mine)
      expect(OccasionPolicy::Scope.new(parent, Occasion).resolve).to contain_exactly(childs)
    end
  end
end
