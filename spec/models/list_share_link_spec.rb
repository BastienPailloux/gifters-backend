# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ListShareLink, type: :model do
  let(:owner) { create(:user) }

  describe 'token' do
    it 'is generated on creation, url-safe, 32 characters at least' do
      link = create(:list_share_link, owner: owner)
      expect(link.token).to match(/\A[A-Za-z0-9_-]{32,}\z/)
    end

    it 'is unique' do
      tokens = Array.new(3) { create(:list_share_link, owner: create(:user)).token }
      expect(tokens.uniq.size).to eq(3)
    end
  end

  describe 'owner' do
    it 'cannot be a guest' do
      link = build(:list_share_link, owner: create(:guest_user), created_by: owner)
      expect(link).not_to be_valid
      expect(link.errors[:owner]).to be_present
    end
  end

  describe '#regenerate_list_share_link!' do
    it 'revokes the previous link and leaves a single active one' do
      first = owner.regenerate_list_share_link!(by: owner)
      second = owner.regenerate_list_share_link!(by: owner)

      expect(first.reload.revoked_at).to be_present
      expect(described_class.active.where(owner: owner)).to eq([second])
      expect(owner.list_share_link).to eq(second)
    end
  end

  describe '#revoke_list_share_links!' do
    it 'revokes every active link' do
      owner.regenerate_list_share_link!(by: owner)
      owner.revoke_list_share_links!
      expect(owner.list_share_link).to be_nil
    end
  end

  describe '.find_active' do
    it 'finds an active link by token' do
      link = owner.regenerate_list_share_link!(by: owner)
      expect(described_class.find_active(link.token)).to eq(link)
    end

    it 'returns nil for an unknown token' do
      expect(described_class.find_active('inconnu')).to be_nil
    end

    it 'returns nil for a revoked token' do
      link = owner.regenerate_list_share_link!(by: owner)
      link.revoke!
      expect(described_class.find_active(link.token)).to be_nil
      expect(link).not_to be_active
    end
  end

  describe '.manageable_by?' do
    it 'is true for the owner' do
      expect(described_class.manageable_by?(owner, owner)).to be(true)
    end

    it 'is true for the parent of a managed profile' do
      child = create(:managed_user)
      expect(described_class.manageable_by?(child, child.parent)).to be(true)
    end

    it 'is false for another member' do
      expect(described_class.manageable_by?(owner, create(:user))).to be(false)
    end

    it 'is false for the parent when the owner is standard' do
      expect(described_class.manageable_by?(owner, create(:user))).to be(false)
    end

    it 'is false for the parent of another managed profile' do
      child = create(:managed_user)
      expect(described_class.manageable_by?(child, create(:user))).to be(false)
    end
  end
end
