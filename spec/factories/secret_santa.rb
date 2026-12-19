# frozen_string_literal: true

FactoryBot.define do
  factory :secret_santa_assignment do
    occasion
    association :giver, factory: :user
    association :receiver, factory: :user
  end
end
