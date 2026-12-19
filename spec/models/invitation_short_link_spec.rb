# frozen_string_literal: true

require 'rails_helper'

# Invitations v2 (GIF-13) : lien court gifters.fr/i/<code>, valable 7 jours, révocable, régénérable.
RSpec.describe Invitation, type: :model do
  let(:admin) { create(:user) }
  let(:group) { create(:group).tap { |g| g.add_user(admin, 'admin') } }

  describe 'code' do
    it 'gets a readable code like k7p2-mx on create' do
      invitation = create(:invitation, group: group, created_by: admin)

      expect(invitation.code).to match(/\A[a-z2-9]{4}-[a-z2-9]{2}\z/)
    end

    it 'leaves out the characters that read alike (0 o 1 l i)' do
      codes = Array.new(200) { described_class.generate_code }

      expect(codes.join.delete('-')).not_to match(/[01oli]/)
    end

    it 'draws another code when the first one is taken' do
      taken = create(:invitation, group: group, created_by: admin)
      allow(described_class).to receive(:generate_code).and_return(taken.code, 'abcd-ef')

      expect(create(:invitation, group: group, created_by: admin).code).to eq('abcd-ef')
    end

    it 'is unique' do
      taken = create(:invitation, group: group, created_by: admin)

      expect(build(:invitation, group: group, created_by: admin, code: taken.code)).not_to be_valid
    end
  end

  describe '.from_code' do
    let!(:invitation) { create(:invitation, group: group, created_by: admin, code: 'k7p2-mx') }

    it 'finds the invitation typed in capitals, without the dash or with spaces' do
      expect(described_class.from_code('k7p2-mx')).to eq(invitation)
      expect(described_class.from_code('K7P2MX')).to eq(invitation)
      expect(described_class.from_code(' k7p2 mx ')).to eq(invitation)
    end

    it 'only finds member invitations through .short_links' do
      admin_invitation = create(:invitation, :admin, group: group, created_by: admin)

      expect(described_class.short_links.from_code(admin_invitation.code)).to be_nil
      expect(described_class.short_links.from_code('k7p2-mx')).to eq(invitation)
    end

    it 'finds nothing for a blank or unknown code' do
      expect(described_class.from_code(nil)).to be_nil
      expect(described_class.from_code('')).to be_nil
      expect(described_class.from_code('zzzz-zz')).to be_nil
    end
  end

  describe 'expiration' do
    it 'is valid 7 days' do
      freeze_time do
        invitation = create(:invitation, group: group, created_by: admin)

        expect(invitation.expires_at).to eq(7.days.from_now)
      end
    end

    it 'is active until it expires or is revoked' do
      invitation = create(:invitation, group: group, created_by: admin)
      expect(invitation).to be_active
      expect(described_class.active).to include(invitation)

      travel 7.days + 1.second do
        expect(invitation).to be_expired
        expect(invitation).not_to be_active
        expect(described_class.active).not_to include(invitation)
      end
    end

    it 'is no longer active once revoked' do
      invitation = create(:invitation, group: group, created_by: admin)
      invitation.revoke!

      expect(invitation.reload).to be_revoked
      expect(invitation).not_to be_active
      expect(described_class.active).not_to include(invitation)
    end
  end

  describe 'Group#invitation_link' do
    it 'is the most recent active member invitation of the circle' do
      group.invitations.delete_all
      create(:invitation, :admin, group: group, created_by: admin)
      old = create(:invitation, group: group, created_by: admin, created_at: 2.days.ago)
      recent = create(:invitation, group: group, created_by: admin)
      create(:invitation, group: group, created_by: admin, revoked_at: Time.current)

      expect(group.invitation_link).to eq(recent)
      recent.revoke!
      expect(group.reload.invitation_link).to eq(old)
    end

    it 'is nil when every link expired' do
      group.invitations.update_all(expires_at: 1.minute.ago) # rubocop:disable Rails/SkipsModelValidations

      expect(group.invitation_link).to be_nil
    end
  end

  describe 'Group#regenerate_invitation_link!' do
    it 'revokes the active member links and creates a new one, valid 7 days' do
      previous = create(:invitation, group: group, created_by: admin)

      fresh = group.regenerate_invitation_link!(by: admin)

      expect(previous.reload).to be_revoked
      expect(fresh).to be_active
      expect(fresh.created_by).to eq(admin)
      expect(fresh.role).to eq('member')
      expect(group.reload.invitation_link).to eq(fresh)
    end
  end

  # Deux admins qui régénèrent en même temps ne doivent pas laisser deux liens actifs :
  # la ligne du cercle est verrouillée le temps de révoquer puis recréer.
  describe 'concurrent regenerations' do
    it 'locks the row of the circle while revoking and creating' do
      expect(group).to receive(:lock!).and_call_original

      group.regenerate_invitation_link!(by: admin)
    end

    it 'locks the row of the circle while revoking' do
      expect(group).to receive(:lock!).and_call_original

      group.revoke_invitation_links!
    end
  end

  describe 'Group#revoke_invitation_links!' do
    it 'revokes every active member link' do
      group.regenerate_invitation_link!(by: admin)

      group.revoke_invitation_links!

      expect(group.reload.invitation_link).to be_nil
    end
  end
end
