require 'rails_helper'

RSpec.describe GiftIdea, type: :model do
  # Créer des utilisateurs et un groupe partagé pour les tests
  let(:creator) { create(:user) }
  let(:receiver) { create(:user) }
  let(:group) { create(:group) }

  before do
    # S'assurer que les utilisateurs partagent un groupe
    create(:membership, user: creator, group: group)
    create(:membership, user: receiver, group: group)
  end

  # Sujet valide pour les tests de validation
  subject {
    gift = build(:gift_idea,
      title: "Test Gift",
      link: "https://example.com/gift",
      created_by: creator
    )
    gift.recipients << receiver
    gift
  }

  describe 'validations' do
    it { should validate_presence_of(:title) }
    it { should validate_inclusion_of(:status).in_array(GiftIdea::STATUSES) }
    it { should validate_numericality_of(:price).is_greater_than_or_equal_to(0).allow_nil }

    context 'when validating link format' do
      it 'is invalid with an invalid URL format' do
        gift_idea = build(:gift_idea, link: 'invalid-url', created_by: creator)
        gift_idea.recipients << receiver
        expect(gift_idea).not_to be_valid
        expect(gift_idea.errors[:link]).to include("n'est pas une URL valide")
      end
    end
  end

  describe 'occasion' do
    def build_gift(occasion)
      GiftIdea.new(title: 'Livre', created_by: creator, recipients: [receiver], occasion: occasion)
    end

    it { should belong_to(:occasion).optional }

    it 'is valid without occasion ("Toujours")' do
      expect(build_gift(nil)).to be_valid
    end

    it 'is valid for an occasion of a circle of the creator' do
      expect(build_gift(create(:occasion, group: group))).to be_valid
    end

    it 'is invalid for an occasion of a circle the creator is not in' do
      gift = build_gift(create(:occasion, group: create(:group)))
      expect(gift).not_to be_valid
      expect(gift.errors[:occasion]).to be_present
    end
  end

  describe 'associations' do
    # Désactiver temporairement la validation personnalisée pour les tests d'association
    before do
      allow_any_instance_of(GiftIdea).to receive(:creator_and_recipients_have_common_group).and_return(true)
      allow_any_instance_of(GiftIdea).to receive(:at_least_one_recipient).and_return(true)
    end

    it { should belong_to(:created_by).class_name('User') }
    it { should have_many(:gift_recipients).dependent(:destroy) }
    it { should have_many(:recipients).through(:gift_recipients).source(:user) }
  end

  describe 'callbacks' do
    it 'sets default status to available if not specified' do
      gift_idea = build(:gift_idea, status: nil, created_by: creator)
      gift_idea.recipients << receiver
      gift_idea.valid?
      expect(gift_idea.status).to eq('available')
    end

    it 'does not override status if already set' do
      gift_idea = build(:gift_idea, status: 'reserved', created_by: creator)
      gift_idea.recipients << receiver
      gift_idea.valid?
      expect(gift_idea.status).to eq('reserved')
    end
  end

  describe 'constants' do
    it 'defines valid statuses' do
      expect(GiftIdea::STATUSES).to eq(%w[available reserved shared bought])
    end
  end

  describe 'custom validations' do
    context 'when creator and recipients have common group' do
      it 'is valid' do
        gift_idea = build(:gift_idea, created_by: creator)
        gift_idea.recipients << receiver
        expect(gift_idea).to be_valid
      end
    end

    context 'when creator and recipients have no common group' do
      let(:other_user) { create(:user) }

      it 'is invalid' do
        gift_idea = build(:gift_idea, created_by: creator)
        gift_idea.recipients << other_user
        expect(gift_idea).not_to be_valid
        expect(gift_idea.errors[:recipients]).to include("must all be in a common group with you or be a family member")
      end
    end

    context 'when creator and recipient are the same person' do
      it 'is valid' do
        gift_idea = build(:gift_idea, created_by: creator)
        gift_idea.recipients << creator
        expect(gift_idea).to be_valid
      end
    end

    context 'when no recipients' do
      it 'is invalid' do
        gift_idea = build(:gift_idea, created_by: creator)
        gift_idea.recipients.clear
        expect(gift_idea).not_to be_valid
        expect(gift_idea.errors[:base]).to include("Gift idea must have at least one recipient")
      end
    end
  end

  describe '#mark_as_buying' do
    it 'changes status to reserved' do
      gift_idea = build(:gift_idea, created_by: creator)
      gift_idea.recipients << receiver
      gift_idea.save!

      gift_idea.mark_as_buying
      expect(gift_idea.reload.status).to eq('reserved')
    end
  end

  describe '#mark_as_bought' do
    it 'changes status to bought' do
      gift_idea = build(:gift_idea, status: 'reserved', created_by: creator)
      gift_idea.recipients << receiver
      gift_idea.save!

      gift_idea.mark_as_bought
      expect(gift_idea.reload.status).to eq('bought')
    end
  end

  describe '#visible_to?' do
    let(:group_member) { create(:user) }
    let(:non_group_member) { create(:user) }

    before do
      # S'assurer que tout le monde est dans le bon groupe
      create(:membership, user: group_member, group: group)
    end

    context 'when gift idea is proposed' do
      let!(:gift_idea) do
        # Créer un GiftIdea en désactivant les validations pour les tests
        idea = GiftIdea.new(title: 'Test Gift', status: 'available', created_by: creator)
        idea.recipients << receiver
        idea.save(validate: false)
        idea
      end

      it 'is visible to creator' do
        expect(gift_idea.visible_to?(creator)).to be true
      end

      it 'is not visible to recipient' do
        expect(gift_idea.visible_to?(receiver)).to be false
      end

      it 'is visible to group members' do
        expect(gift_idea.visible_to?(group_member)).to be true
      end

      it 'is not visible to non-group members' do
        expect(gift_idea.visible_to?(non_group_member)).to be false
      end
    end

    context 'when gift idea is buying' do
      let!(:gift_idea) do
        idea = GiftIdea.new(title: 'Test Gift', status: 'reserved', created_by: creator)
        idea.recipients << receiver
        idea.save(validate: false)
        idea
      end

      it 'is visible to creator' do
        expect(gift_idea.visible_to?(creator)).to be true
      end

      it 'is not visible to recipient' do
        expect(gift_idea.visible_to?(receiver)).to be false
      end

      it 'is visible to group members' do
        expect(gift_idea.visible_to?(group_member)).to be true
      end
    end

    context 'when gift idea is bought' do
      let!(:gift_idea) do
        idea = build(:gift_idea, status: 'bought', created_by: creator)
        idea.recipients << receiver
        idea.save(validate: false)
        idea
      end

      it 'is visible to creator' do
        expect(gift_idea.visible_to?(creator)).to be true
      end

      it 'is not visible to recipient' do
        expect(gift_idea.visible_to?(receiver)).to be false
      end

      it 'is not visible to group members' do
        expect(gift_idea.visible_to?(group_member)).to be false
      end
    end

    context 'when the user is a recipient (even if also creator)' do
      it 'returns false regardless of status' do
        gift = GiftIdea.new(title: 'Wishlist Gift', status: 'available', created_by: creator)
        gift.recipients << creator
        gift.save(validate: false)
        expect(gift.visible_to?(creator)).to be false
      end

      it 'returns false even when bought' do
        gift = GiftIdea.new(title: 'Wishlist Gift', status: 'bought', created_by: creator)
        gift.recipients << creator
        gift.save(validate: false)
        expect(gift.visible_to?(creator)).to be false
      end
    end
  end

  describe '.visible_to_user' do
    let(:user) { create(:user) }
    let(:other_user) { create(:user) }
    let(:shared_group) { create(:group) }

    before do
      create(:membership, user: user, group: shared_group)
      create(:membership, user: other_user, group: shared_group)
    end

    context 'when user is both creator and recipient' do
      it 'excludes the gift from visible scope' do
        gift = GiftIdea.new(title: 'My Wishlist', status: 'available', created_by: user)
        gift.recipients << user
        gift.save(validate: false)
        expect(GiftIdea.visible_to_user(user)).not_to include(gift)
      end
    end

    context 'bought gifts' do
      it 'excludes bought gifts for users who are neither creator nor buyer' do
        buyer = create(:user)
        # other_user creates a gift for a third recipient that shares a group with user
        third_user = create(:user)
        create(:membership, user: third_user, group: shared_group)
        gift = GiftIdea.new(title: 'Bought Gift', status: 'bought', created_by: other_user, buyer: buyer)
        gift.recipients << third_user
        gift.save(validate: false)
        expect(GiftIdea.visible_to_user(user)).not_to include(gift)
      end

      it 'includes bought gifts for the buyer' do
        # user is the buyer of a gift created by other_user for a third recipient
        third_user = create(:user)
        create(:membership, user: third_user, group: shared_group)
        gift = GiftIdea.new(title: 'Bought Gift', status: 'bought', created_by: other_user, buyer: user)
        gift.recipients << third_user
        gift.save(validate: false)
        expect(GiftIdea.visible_to_user(user)).to include(gift)
      end
    end
  end

  describe 'wish fields' do
    it 'accepts a nil or known desire_level and rejects others' do
      subject.desire_level = nil
      expect(subject).to be_valid
      subject.desire_level = 'really_want'
      expect(subject).to be_valid
      subject.desire_level = 'huge'
      expect(subject).not_to be_valid
    end

    it 'validates kind with default object' do
      expect(GiftIdea.new.kind).to eq('object')
      subject.kind = 'experience'
      expect(subject).to be_valid
      subject.kind = 'service'
      expect(subject).not_to be_valid
    end

    it 'is valid without link nor price' do
      subject.link = nil
      subject.price = nil
      expect(subject).to be_valid
    end

    describe '.merchant_from' do
      it 'extracts the host without www' do
        expect(GiftIdea.merchant_from('https://www.fnac.com/a123')).to eq('fnac.com')
        expect(GiftIdea.merchant_from('https://WWW.Fnac.COM/a')).to eq('fnac.com')
      end

      it 'returns nil for invalid or blank links' do
        expect(GiftIdea.merchant_from('pas une url')).to be_nil
        expect(GiftIdea.merchant_from(nil)).to be_nil
      end
    end

    describe 'merchant derivation' do
      it 'derives the merchant from the link and follows link changes' do
        subject.link = 'https://www.fnac.com/x'
        subject.save!
        expect(subject.merchant).to eq('fnac.com')
        subject.update!(link: 'https://decathlon.fr/y')
        expect(subject.merchant).to eq('decathlon.fr')
      end

      it 'keeps a manual merchant without link' do
        subject.link = nil
        subject.merchant = 'Le marché de Noël'
        subject.save!
        expect(subject.merchant).to eq('Le marché de Noël')
      end

      it 'keeps a manual merchant when the link changes' do
        subject.link = 'https://www.fnac.com/x'
        subject.save!
        subject.update!(merchant: 'Boutique du coin')
        subject.update!(link: 'https://decathlon.fr/y')
        expect(subject.merchant).to eq('Boutique du coin')
      end
    end
  end
end
