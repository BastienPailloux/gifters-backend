# frozen_string_literal: true

FactoryBot.define do
  factory :comment do
    gift_idea
    user
    body { 'Je la commande vendredi.' }
  end
end
