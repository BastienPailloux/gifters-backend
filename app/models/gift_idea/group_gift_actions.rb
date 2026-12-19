# frozen_string_literal: true

class GiftIdea
  # Actions d'un cadeau à plusieurs (GIF-10) : lancer, participer, compléter, se retirer,
  # changer d'organisateur ou d'objectif. Chaque action verrouille la ligne du cadeau et relit
  # les totaux : deux participations simultanées ne peuvent pas dépasser l'objectif.
  # Comme les réservations, aucune n'écrit updated_at (le destinataire ne doit rien voir bouger).
  module GroupGiftActions
    extend ActiveSupport::Concern

    InvalidTransition = Reservation::InvalidTransition
    GroupGiftError = GroupGift::GroupGiftError
    GoalExceeded = GroupGift::GoalExceeded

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
        end
      end
    end

    def start_group_gift!(organizer, goal: nil, amount: nil)
      goal = (goal.presence || price).to_d
      check_start!(organizer, goal, amount)

      transaction do
        persist_start!(organizer, goal)
        contribute!(organizer, amount) if amount.present?
      end
      self
    end

    # Participer, ou changer sa part (une seule par personne).
    def contribute!(user, amount)
      with_pot_locked do
        ensure_member!(user)
        contribution = contributions.find_or_initialize_by(user: user)
        others = collected_amount - contribution.amount.to_d
        raise GoalExceeded, goal_amount - others if others + amount.to_d > goal_amount

        contribution.update!(amount: amount)
      end
    end

    # « Compléter seul » / « Compléter les 30 € » : sa part finance exactement le reste.
    def complete!(user)
      with_pot_locked do
        ensure_member!(user)
        raise GroupGiftError, 'already funded' unless remaining_amount.positive?

        contribution = contributions.find_or_initialize_by(user: user)
        contribution.update!(amount: contribution.amount.to_d + remaining_amount)
      end
    end

    def withdraw!(user)
      with_pot_locked { contributions.where(user: user).delete_all }
    end

    def change_organizer!(new_organizer)
      with_pot_locked do
        ensure_member!(new_organizer)
        update_columns(buyer_id: new_organizer.id) # rubocop:disable Rails/SkipsModelValidations -- cf. Reservation#persist_transition
        self.buyer = new_organizer
      end
    end

    def update_goal!(goal)
      with_pot_locked do
        goal = goal.to_d
        raise GroupGiftError, 'a positive goal is required' unless goal.positive?
        raise GoalExceeded, goal - collected_amount if goal < collected_amount

        update_columns(goal_amount: goal) # rubocop:disable Rails/SkipsModelValidations -- cf. Reservation#persist_transition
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

    private

    def check_start!(organizer, goal, amount)
      raise GroupGiftError, 'group gift not allowed' unless group_gift_possible?
      raise InvalidTransition, "cannot share a #{status} gift" unless startable_by?(organizer)

      ensure_member!(organizer)
      raise GroupGiftError, 'a positive goal is required' unless goal.positive?
      raise GoalExceeded, goal if amount.present? && amount.to_d > goal
    end

    # Écriture conditionnelle sur le statut et l'acheteur lus, comme Reservation#persist_transition.
    def persist_start!(organizer, goal)
      columns = { status: 'shared', buyer_id: organizer.id, goal_amount: goal }
      rows = GiftIdea.where(id: id, status: status, buyer_id: buyer_id).update_all(columns) # rubocop:disable Rails/SkipsModelValidations -- cf. Reservation#persist_transition
      raise InvalidTransition, 'gift changed concurrently' if rows.zero?

      apply_transition(columns, organizer)
    end

    def startable_by?(organizer)
      status == 'available' || (status == 'reserved' && buyer_id == organizer.id)
    end

    def ensure_member!(user)
      raise GroupGiftError, 'not allowed to take part in this group gift' unless group_gift_member?(user)
    end

    def with_pot_locked
      transaction do
        lock!
        contributions.reset
        raise InvalidTransition, "#{status} gift is not a group gift" unless status == 'shared'

        yield
        contributions.reset
        self
      end
    end
  end
end
