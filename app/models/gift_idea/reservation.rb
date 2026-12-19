# frozen_string_literal: true

class GiftIdea
  # Réserver (« Je m'en occupe »), annuler, marquer acheté, et statut affiché par spectateur.
  module Reservation
    extend ActiveSupport::Concern

    class InvalidTransition < StandardError; end

    def reserve!(user)
      raise InvalidTransition, "cannot reserve a #{status} gift" unless status == 'available'

      persist_transition(status: 'reserved', buyer: user)
    end

    def cancel_reservation!
      raise InvalidTransition, 'nothing to cancel' if status == 'available'

      persist_transition(status: 'available', buyer: nil)
    end

    def mark_bought!(user = buyer)
      raise InvalidTransition, 'already bought' if status == 'bought'

      persist_transition(status: 'bought', buyer: user)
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

    def mark_as_bought(user = nil)
      mark_bought!(user || buyer)
    rescue InvalidTransition
      false
    end

    def cancel_purchase
      cancel_reservation!
    rescue InvalidTransition
      false
    end

    private

    # Seuls statut et acheteur changent : un cadeau devenu invalide (ex. créateur sorti du
    # cercle) doit rester réservable. updated_at n'est pas touché, sinon le destinataire
    # verrait son souhait changer sans l'avoir modifié.
    def persist_transition(attrs)
      assign_attributes(attrs)
      save!(validate: false, touch: false)
    end
  end
end
