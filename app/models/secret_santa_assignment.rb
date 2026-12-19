# frozen_string_literal: true

# Résultat du tirage au sort (GIF-12) : `giver` offre à `receiver`. Privé : seul le donneur (ou le
# parent d'un donneur géré) voit sa ligne ; l'admin du cercle ne voit pas celles des autres
# (Occasion#secret_santa_assignments_for).
class SecretSantaAssignment < ApplicationRecord
  belongs_to :occasion
  belongs_to :giver, class_name: 'User'
  belongs_to :receiver, class_name: 'User'

  scope :involving, ->(user) { where(giver_id: user.id).or(where(receiver_id: user.id)) }
end
