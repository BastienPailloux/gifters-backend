# frozen_string_literal: true

# Engagement d'une personne dans un cadeau à plusieurs : ce qu'elle doit à l'organisateur.
# Pas de paiement en ligne, on suit qui doit quoi (GIF-10).
class Contribution < ApplicationRecord
  belongs_to :gift_idea
  belongs_to :user

  validates :amount, presence: true, numericality: { greater_than: 0 }
  validates :user_id, uniqueness: { scope: :gift_idea_id }

  # « Marc participe à la maison de poupée » (GIF-15), une fois par personne : changer sa part
  # ne réécrit rien, se retirer masque l'activité (Activity.visible_to vérifie la participation),
  # revenir remplace l'ancienne (sinon deux lignes, toutes deux visibles à nouveau).
  after_create :record_activity

  private

  def record_activity
    Activity.where(actor: user, verb: 'group_gift_joined', subject: gift_idea).delete_all
    Activity.record!(actor: user, verb: 'group_gift_joined', subject: gift_idea, group: gift_idea.occasion&.group)
  end
end
