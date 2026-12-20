FactoryBot.define do
  factory :user do
    sequence(:name) { |n| "User #{n}" }
    sequence(:email) { |n| "user#{n}@example.com" }
    password { "password" }
    account_type { "standard" }
    confirmed_at { Time.current }

    # Address never verified (Devise :confirmable)
    trait :unconfirmed do
      confirmed_at { nil }
    end

    # Factory pour un compte enfant (managed)
    factory :managed_user do
      email { nil }
      password { nil }
      account_type { "managed" }
      confirmed_at { nil }
      association :parent, factory: :user
    end

    # Factory pour un invité (partage de liste par lien, sans compte)
    factory :guest_user do
      email { nil }
      password { nil }
      account_type { "guest" }
      confirmed_at { nil }
    end
  end
end
