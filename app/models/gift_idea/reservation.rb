# frozen_string_literal: true

class GiftIdea
  # Réserver (« Je m'en occupe »), annuler, marquer acheté, et statut affiché par spectateur.
  module Reservation
    extend ActiveSupport::Concern

    class InvalidTransition < StandardError; end

    def reserve!(user)
      raise InvalidTransition, "cannot reserve a #{status} gift" unless status == 'available'

      persist_transition({ status: 'reserved', buyer: user }, from: GiftIdea.where(status: 'available'))
    end

    # by: la personne qui agit ; pour un cadeau à plusieurs, l'organisateur revérifié sous verrou.
    def cancel_reservation!(by: nil)
      raise InvalidTransition, 'nothing to cancel' if status == 'available'
      return cancel_group_gift!(by: by) if status == 'shared' && by

      # Statut et acheteur tels qu'ils ont été lus (et autorisés) : si le cadeau a changé de
      # main entre-temps (annulé puis réservé par un autre, acheté), rien n'est effacé.
      persist_transition({ status: 'available', buyer: nil }, from: GiftIdea.where(status: status, buyer_id: buyer_id))
    end

    def mark_bought!(user = buyer, by: nil)
      raise InvalidTransition, 'already bought' if status == 'bought'
      return mark_group_gift_bought!(by: by) if status == 'shared'

      persist_transition({ status: 'bought', buyer: user }, from: GiftIdea.where.not(status: 'bought'))
    end

    # Le destinataire ne voit jamais l'avancement de ses souhaits.
    def hidden_status_for?(viewer)
      is_recipient?(viewer)
    end

    def display_status_for(viewer)
      return :available if hidden_status_for?(viewer)

      case status
      when 'reserved' then buyer_id == viewer.id ? :reserved_by_me : :reserved
      when 'shared' then :shared
      when 'bought' then :bought
      else :available
      end
    end

    # Anciennes API : renvoient vrai en cas de succès, faux si la transition est impossible.
    def mark_as_buying(user = nil)
      reserve!(user)
    rescue InvalidTransition
      false
    end

    def mark_as_bought(user = nil, by: nil)
      mark_bought!(user || buyer, by: by)
    rescue InvalidTransition
      false
    end

    def cancel_purchase(by: nil)
      cancel_reservation!(by: by)
    rescue InvalidTransition
      false
    end

    private

    # Seuls statut et acheteur sont écrits (jamais les autres attributs modifiés en mémoire),
    # sans validation : un cadeau devenu invalide (ex. créateur sorti du cercle) doit rester
    # réservable. updated_at n'est pas touché, sinon le destinataire verrait son souhait
    # changer sans l'avoir modifié.
    # Écriture conditionnelle (`from` : statuts de départ admis) : si une autre requête a
    # changé le statut entre-temps (ex. deux réservations simultanées), aucune ligne n'est
    # modifiée et la transition échoue, sans écraser le premier acheteur.
    def persist_transition(attrs, from:)
      buyer = attrs.fetch(:buyer)
      columns = { status: attrs.fetch(:status), buyer_id: buyer&.id }
      # Redevenu disponible : un éventuel cadeau à plusieurs disparaît avec ses participations.
      columns[:goal_amount] = nil if columns[:status] == 'available'

      transaction do
        rows = from.where(id: id).update_all(columns) # rubocop:disable Rails/SkipsModelValidations -- voulu, cf. ci-dessus
        raise InvalidTransition, 'gift changed concurrently' if rows.zero?

        contributions.delete_all if columns[:status] == 'available'
      end
      apply_transition(columns, buyer)
    end

    def apply_transition(columns, buyer)
      assign_attributes(columns.except(:buyer_id))
      self.buyer = buyer
      clear_attribute_changes(columns.keys.map(&:to_s))
      contributions.reset
      self
    end
  end
end
