# frozen_string_literal: true

FactoryBot.define do
  factory :list_share_link do
    association :owner, factory: :user
    created_by { owner }
  end
end
