# frozen_string_literal: true

class GiftIdea
  # Souhait (voulu par le destinataire) vs idée secrète, et règles de visibilité.
  # Le scope SQL `visible_to_user` et `#visible_to?` doivent rester équivalents.
  module Visibility
    extend ActiveSupport::Concern

    included do
      # Souhaits : le créateur est destinataire, ou parent d'un destinataire (miroir SQL de #wish?).
      scope :wishes, lambda {
        where(<<~SQL.squish)
          EXISTS (
            SELECT 1 FROM gift_recipients wish_recipients
            INNER JOIN users wish_users ON wish_users.id = wish_recipients.user_id
            WHERE wish_recipients.gift_idea_id = gift_ideas.id
              AND (wish_recipients.user_id = gift_ideas.created_by_id
                   OR wish_users.parent_id = gift_ideas.created_by_id)
          )
        SQL
      }

      # Scope principal pour les idées visibles par un utilisateur
      # Mirrors #visible_to? in SQL: a recipient sees only wishes FOR them (created by them
      # or by their parent), never secret ideas; bought gifts are only visible to their
      # creator, buyer and group gift participants; otherwise creator or common groups.
      scope :visible_to_user, lambda { |user|
        received_ids = GiftRecipient.where(user_id: user.id).select(:gift_idea_id)

        where.not(id: received_ids).and(
          created_by_user(user)
            .or(where(status: 'bought', buyer_id: user.id))
            .or(where(status: 'bought', id: Contribution.where(user_id: user.id).select(:gift_idea_id)))
            .or(for_users_in_common_groups(user).where.not(status: 'bought'))
        ).or(where(id: received_ids, created_by_id: [user.id, user.parent_id].compact))
      }
    end

    class_methods do
      # Souhaits affichés sur la liste publique d'une personne (GIF-14) : le propriétaire est le
      # seul destinataire, disponibles, hors cadeau à plusieurs. Avec `reserved_by:` (un invité),
      # s'ajoutent les souhaits de cette liste qu'il a lui-même réservés ; avec `any_reservation:`,
      # tous les souhaits réservés (pour répondre « déjà réservé » plutôt que 404).
      def on_public_list_of(owner, reserved_by: nil, any_reservation: false)
        only_owner = wishes.where(<<~SQL.squish, owner_id: owner.id)
          gift_ideas.group_gift_allowed = FALSE
          AND EXISTS (SELECT 1 FROM gift_recipients owner_recipients
                      WHERE owner_recipients.gift_idea_id = gift_ideas.id AND owner_recipients.user_id = :owner_id)
          AND NOT EXISTS (SELECT 1 FROM gift_recipients other_recipients
                          WHERE other_recipients.gift_idea_id = gift_ideas.id AND other_recipients.user_id <> :owner_id)
        SQL
        return only_owner.where(status: %w[available reserved]) if any_reservation

        listed = only_owner.where(status: 'available')
        reserved_by ? listed.or(only_owner.where(status: 'reserved', buyer_id: reserved_by.id)) : listed
      end
    end

    # Souhait : ce que le destinataire veut (créé par lui, ou par son parent pour lui).
    def wish?
      recipients.any? { |r| r.id == created_by_id || r.parent_id == created_by_id }
    end

    # Idée secrète : notée par quelqu'un d'autre, invisible pour les destinataires.
    def secret_idea?
      !wish?
    end

    # Souhait POUR ce destinataire : créé par lui, ou par son parent.
    def wish_for?(user)
      is_recipient?(user) && (created_by_id == user.id || (user.parent_id.present? && created_by_id == user.parent_id))
    end

    def visible_to?(user)
      # Un destinataire ne voit que les souhaits pour lui (quel que soit le statut),
      # jamais les idées secrètes ni les souhaits d'un co-destinataire
      return wish_for?(user) if is_recipient?(user)

      # Acheté : le créateur, l'acheteur (organisateur) et les participants d'un cadeau à plusieurs
      return bought_visible_to?(user) if status == 'bought'

      # Le créateur peut toujours voir ses propres cadeaux
      return true if created_by_id == user.id

      # Pour les autres utilisateurs, ils doivent avoir un groupe en commun avec tous les destinataires
      recipients.all? { |r| user.has_common_group_with?(r) }
    end

    private

    # Acheté : le créateur, l'acheteur (organisateur) et les participants d'un cadeau à plusieurs
    def bought_visible_to?(user)
      created_by_id == user.id || buyer_id == user.id || contributions.any? { |c| c.user_id == user.id }
    end
  end
end
