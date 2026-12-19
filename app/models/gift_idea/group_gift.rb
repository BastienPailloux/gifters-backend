# frozen_string_literal: true

class GiftIdea
  # Cadeau à plusieurs (statut `shared`, GIF-10) : un organisateur (`buyer`, celui qui achète),
  # un objectif (`goal_amount`, prix par défaut) et l'engagement de chacun (`Contribution`).
  # Pas de paiement en ligne : on suit qui doit quoi à l'organisateur.
  # Le pot (organisateur, participants, montants) est invisible au destinataire et aux parents
  # d'un destinataire géré. Les actions sont dans GiftIdea::GroupGiftActions.
  module GroupGift
    extend ActiveSupport::Concern

    InvalidTransition = Reservation::InvalidTransition

    class GroupGiftError < InvalidTransition; end

    # Montant au-delà de l'objectif : refusé, `remaining` dit ce qu'il reste à financer.
    class GoalExceeded < GroupGiftError
      attr_reader :remaining

      def initialize(remaining)
        @remaining = remaining
        super("goal exceeded, #{remaining} left to fund")
      end
    end

    included do
      has_many :contributions, -> { order(:created_at, :id) }, dependent: :delete_all, inverse_of: :gift_idea
      has_many :participants, through: :contributions, source: :user

      validates :goal_amount, numericality: { greater_than: 0 }, allow_nil: true
    end

    def organizer
      buyer
    end

    def organizer_id
      buyer_id
    end

    def group_gift?
      status == 'shared' || (status == 'bought' && goal_amount.present?)
    end

    # Le destinataire et, s'il est géré, ses parents ne voient rien du pot.
    def group_gift_hidden_for?(viewer)
      return true if is_recipient?(viewer)

      recipients.any? { |recipient| recipient.managed? && recipient.parent_id == viewer.id }
    end

    # Peut participer ou organiser : voit le cadeau, le pot ne lui est pas caché, et il partage
    # un cercle avec chaque destinataire (le créateur d'une idée voit toujours son idée, même
    # sorti du cercle : il ne doit pas pour autant rester organisateur ni participant).
    def group_gift_member?(user)
      !group_gift_hidden_for?(user) && GiftIdeaPolicy.new(user, self).show? &&
        recipients.all? { |recipient| user.has_common_group_with?(recipient) }
    end

    # Un souhait n'est à plusieurs que si son destinataire l'a accepté ; une idée secrète
    # peut toujours l'être.
    def group_gift_possible?
      group_gift_allowed? || secret_idea?
    end

    def collected_amount
      contributions.loaded? ? contributions.sum { |c| c.amount.to_d } : contributions.sum(:amount).to_d
    end

    def remaining_amount
      [goal_amount.to_d - collected_amount, 0].max
    end

    def funded?
      group_gift? && remaining_amount.zero?
    end

    # « Ta part » : zéro si la personne ne participe pas.
    def share_of(user)
      contribution = contributions.find { |c| c.user_id == user.id }
      contribution ? contribution.amount.to_d : 0.to_d
    end

    # « Fini les remboursements oubliés » : ce que chaque participant doit à l'organisateur.
    def owed_to_organizer
      contributions.reject { |c| c.user_id == buyer_id }
    end
  end
end
