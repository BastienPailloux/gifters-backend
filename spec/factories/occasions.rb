# frozen_string_literal: true

FactoryBot.define do
  factory :occasion do
    association :group
    kind { 'christmas' }
    sequence(:title) { |n| "Occasion #{n}" }
    date { Date.current + 30 }

    trait :wedding do
      kind { 'wedding' }
    end

    trait :birthday do
      kind { 'birthday' }
      title { nil }
      celebrated_user do
        create(:user).tap { |user| create(:membership, user: user, group: group) }
      end
    end
  end
end
