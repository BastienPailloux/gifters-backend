# frozen_string_literal: true

class GiftIdea
  # Départ d'un cadeau à plusieurs (GIF-10) : quitter un cercle ou supprimer son compte.
  module GroupGiftDeparture
    extend ActiveSupport::Concern

    InvalidTransition = Reservation::InvalidTransition

    class_methods do
      # Départ d'un cercle (ou suppression du compte, `all: true`) : la personne sort des cadeaux
      # à plusieurs qu'elle ne voit plus ; si elle organisait, l'organisation passe au premier
      # participant encore éligible, sinon le pot est annulé. Un cadeau acheté n'est pas touché
      # (on garde la trace de qui doit quoi).
      def leave_group_gifts!(user, all: false)
        ids = Contribution.where(user_id: user.id).select(:gift_idea_id)
        fresh_user = User.find(user.id)
        shared.where(buyer_id: user.id).or(shared.where(id: ids)).find_each do |gift|
          gift.leave_group_gift!(fresh_user) if all || !gift.group_gift_member?(fresh_user)
        rescue InvalidTransition
          next # acheté ou annulé entre-temps : rien à quitter, le départ ne doit pas échouer
        end
      end
    end

    # La personne sort du pot ; l'organisation passe au premier participant éligible restant,
    # sinon le cadeau redevient disponible.
    def leave_group_gift!(user)
      with_pot_locked do
        contributions.where(user_id: user.id).delete_all
        next unless buyer_id == user.id

        successor = contributions.reload.map(&:user).find { |candidate| group_gift_member?(candidate) }
        successor ? update_columns(buyer_id: successor.id) : cancel_reservation! # rubocop:disable Rails/SkipsModelValidations -- cf. Reservation#persist_transition
      end
    end
  end
end
