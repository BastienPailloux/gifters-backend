# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Identity, type: :model do
  subject { build(:identity) }

  it { is_expected.to belong_to(:user) }
  it { is_expected.to validate_presence_of(:uid) }
  it { is_expected.to validate_inclusion_of(:provider).in_array(%w[google_oauth2 apple]) }
  it { is_expected.to validate_uniqueness_of(:uid).scoped_to(:provider) }
  it { is_expected.to validate_uniqueness_of(:provider).scoped_to(:user_id) }

  it 'is destroyed with its user' do
    identity = create(:identity)

    expect { identity.user.destroy }.to change(described_class, :count).by(-1)
  end
end
