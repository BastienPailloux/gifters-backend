# frozen_string_literal: true

# Engagement d'une personne dans un cadeau à plusieurs : ce qu'elle doit à l'organisateur.
# Pas de paiement en ligne, on suit qui doit quoi (GIF-10).
class Contribution < ApplicationRecord
  belongs_to :gift_idea
  belongs_to :user

  validates :amount, presence: true, numericality: { greater_than: 0 }
  validates :user_id, uniqueness: { scope: :gift_idea_id }
end
