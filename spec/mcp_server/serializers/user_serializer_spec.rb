# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Serializers::UserSerializer do
  let(:current_user) { create(:user) }
  let(:group) { create(:group) }

  describe '.serialize_compact' do
    it 'returns id, name, account_type' do
      user = create(:user, name: 'Alice')
      result = described_class.serialize_compact(user)
      expect(result).to eq({ id: user.id, name: 'Alice', account_type: 'standard' })
    end
  end

  describe '.serialize_full' do
    let(:target_user) { create(:user, name: 'Bob') }

    before do
      create(:membership, user: current_user, group: group)
      create(:membership, user: target_user, group: group)
    end

    it 'returns common groups' do
      result = described_class.serialize_full(target_user, current_user)
      expect(result[:common_groups]).to include({ id: group.id, name: group.name })
    end

    it 'includes managed children visible to current_user' do
      child = create(:managed_user, parent: target_user)
      create(:membership, user: child, group: group)
      result = described_class.serialize_full(target_user, current_user)
      expect(result[:managed_children].map { |c| c[:id] }).to include(child.id)
    end

    it 'excludes managed children not visible to current_user' do
      invisible_child = create(:managed_user, parent: target_user)
      result = described_class.serialize_full(target_user, current_user)
      expect(result[:managed_children].map { |c| c[:id] }).not_to include(invisible_child.id)
    end

    it 'returns account_type and name' do
      result = described_class.serialize_full(target_user, current_user)
      expect(result[:name]).to eq('Bob')
      expect(result[:account_type]).to eq('standard')
    end

    it 'returns empty common_groups_via_children when current_user has no children' do
      result = described_class.serialize_full(target_user, current_user)
      expect(result[:common_groups_via_children]).to eq([])
    end

    context 'when current_user has a child who shares a group with target_user' do
      let(:child_group) { create(:group) }
      let(:child) { create(:managed_user, parent: current_user) }

      before do
        create(:membership, user: child, group: child_group)
        create(:membership, user: target_user, group: child_group)
      end

      it 'includes the group with via_child info in common_groups_via_children' do
        result = described_class.serialize_full(target_user, current_user)
        entry = result[:common_groups_via_children].find { |g| g[:id] == child_group.id }
        expect(entry).to include(id: child_group.id, name: child_group.name)
        expect(entry[:via_child]).to include(id: child.id, name: child.name)
      end

      it 'does not include the group in common_groups' do
        result = described_class.serialize_full(target_user, current_user)
        expect(result[:common_groups].map { |g| g[:id] }).not_to include(child_group.id)
      end
    end

    context 'when a group is shared both directly and via a child' do
      let(:shared_group) { create(:group) }
      let(:child) { create(:managed_user, parent: current_user) }

      before do
        create(:membership, user: current_user, group: shared_group)
        create(:membership, user: child, group: shared_group)
        create(:membership, user: target_user, group: shared_group)
      end

      it 'appears only in common_groups, not in common_groups_via_children' do
        result = described_class.serialize_full(target_user, current_user)
        expect(result[:common_groups].map { |g| g[:id] }).to include(shared_group.id)
        expect(result[:common_groups_via_children].map { |g| g[:id] }).not_to include(shared_group.id)
      end
    end
  end
end
