# frozen_string_literal: true

class GiftIdeaPolicy < ApplicationPolicy
  # Scope pour filtrer les gift ideas visibles par l'utilisateur
  class Scope < Scope
    def resolve
      # Collecter tous les IDs de gift ideas visibles
      gift_idea_ids = Set.new

      # 1. Gift ideas visibles par l'utilisateur (scope du modèle)
      gift_idea_ids.merge(scope.visible_to_user(user).pluck(:id))

      # 2. Gift ideas créées par les enfants de l'utilisateur
      children_ids = User.where(parent_id: user.id).pluck(:id)
      if children_ids.any?
        gift_idea_ids.merge(scope.where(created_by_id: children_ids).pluck(:id))
      end

      # 3. Gift ideas dont un enfant est destinataire, sauf celles dont l'utilisateur est
      #    lui-même destinataire (déjà incluses en 1. si elles lui sont visibles)
      if children_ids.any?
        gift_idea_ids.merge(
          GiftRecipient.where(user_id: children_ids)
            .where.not(gift_idea_id: GiftRecipient.where(user_id: user.id).select(:gift_idea_id))
            .pluck(:gift_idea_id)
        )
      end

      # 4. Retourner une relation ActiveRecord avec tous les IDs
      gift_idea_ids.empty? ? scope.none : scope.where(id: gift_idea_ids.to_a)
    end
  end

  def index?
    true # Tout utilisateur authentifié peut lister les gift ideas
  end

  def show?
    return true if record.visible_to?(user)

    # Si c'est une gift idea créée par un enfant
    return true if owned_by_user_or_children?(record)

    # Si c'est une gift idea pour un enfant, sauf si l'utilisateur en est aussi destinataire
    # (visible_to? a déjà tranché : idée secrète ou souhait d'un autre)
    return false if record.is_recipient?(user)

    child_is_recipient?
  end

  def create?
    true # Tout utilisateur authentifié peut créer une gift idea
  end

  def update?
    # Le créateur ou un de ses enfants peut modifier
    return true if owned_by_user_or_children?(record)

    buyer_or_buyer_parent_on_secret_idea?
  end

  def destroy?
    # Le créateur ou un de ses enfants peut supprimer
    return true if owned_by_user_or_children?(record)

    buyer_or_buyer_parent_on_secret_idea?
  end

  def reserve?
    return false if record.hidden_status_for?(user)

    # Un utilisateur peut marquer comme "en cours d'achat" si :
    # - Il n'est pas lui-même destinataire (mais peut acheter pour ses enfants)
    # - Le cadeau est visible pour lui ou pour un de ses enfants
    # - Le cadeau n'est pas déjà en cours d'achat ou acheté
    return false if record.is_recipient?(user)
    return false if record.status.in?(%w[reserved shared])
    return false if record.status == 'bought'

    # Visible pour lui directement
    return true if record.visible_to?(user)

    # Visible via show? (créé par lui/enfant ou enfant destinataire - déjà exclu ci-dessus)
    return true if owned_by_user_or_children?(record)

    # Parent peut acheter pour son enfant destinataire
    return true if child_is_recipient?

    # Visible pour un de ses enfants (enfant partage un groupe avec un destinataire)
    if user.has_children?
      user.children.each do |child|
        # Vérifier que l'enfant n'est pas destinataire
        next if record.is_recipient?(child)
        # Vérifier que l'enfant partage un groupe avec au moins un destinataire
        record.recipients.each do |recipient|
          return true if child.has_common_group_with?(recipient)
        end
      end
    end

    false
  end

  def mark_bought?
    return false if record.hidden_status_for?(user)

    # Un utilisateur peut marquer comme "acheté" si :
    # - Il est l'acheteur (buyer) ou un de ses enfants est l'acheteur
    # - Ou le créateur/parent du créateur
    # - Le cadeau n'est pas déjà acheté
    return false if record.status == 'bought'
    # Cadeau à plusieurs : l'organisateur, une fois l'objectif atteint
    return record.organizer_id == user.id && record.funded? if record.status == 'shared'
    return true if record.buyer_id == user.id

    # Si un enfant est l'acheteur, le parent peut aussi marquer comme acheté
    return true if child_of_user?(record.buyer_id)

    owned_by_user_or_children?(record)
  end

  def cancel_reservation?
    return false if record.hidden_status_for?(user)

    # Un utilisateur peut annuler l'achat si :
    # - Il est l'acheteur ou un de ses enfants est l'acheteur
    # - Le statut est "reserved" ou "shared"
    return false unless record.status.in?(%w[reserved shared])
    return true if record.buyer_id == user.id
    return true if abandoned_guest_reservation?

    # Si un enfant est l'acheteur, le parent peut aussi annuler
    child_of_user?(record.buyer_id)
  end

  # Cadeau à plusieurs (GIF-10) : rien n'est permis au destinataire ni aux parents d'un
  # destinataire géré (GiftIdea#group_gift_member?).
  def start_group_gift?
    return false unless record.group_gift_possible?
    return false unless record.status == 'available' || (record.status == 'reserved' && record.buyer_id == user.id)

    record.group_gift_member?(user)
  end

  def show_group_gift?
    record.group_gift? && record.group_gift_member?(user)
  end

  def contribute?
    record.status == 'shared' && record.group_gift_member?(user)
  end

  def complete?
    contribute? && record.remaining_amount.positive?
  end

  def withdraw?
    record.status == 'shared' && record.share_of(user).positive?
  end

  # Changer d'organisateur ou d'objectif
  def manage_group_gift?
    record.status == 'shared' && record.organizer_id == user.id
  end

  # Anciens noms utilisés par l'API et le sérialiseur
  alias mark_as_buying? reserve?
  alias mark_as_bought? mark_bought?
  alias cancel_buying? cancel_reservation?

  # Annuler l'achat, y compris déjà marqué acheté
  def cancel_purchase?
    return false if record.hidden_status_for?(user)

    return false unless record.status.in?(%w[reserved shared bought])
    return true if record.buyer_id == user.id
    return true if abandoned_guest_reservation?

    child_of_user?(record.buyer_id)
  end

  private

  # Réservation faite par un invité (lien de liste, sans compte) : il ne peut pas revenir
  # la libérer, donc un membre du cercle qui voit le souhait peut le faire (jamais le destinataire).
  def abandoned_guest_reservation?
    record.status == 'reserved' && record.buyer&.guest? &&
      !record.is_recipient?(user) && record.visible_to?(user)
  end

  # L'acheteur (ou son parent) peut modifier / supprimer une idée secrète, jamais un souhait :
  # sur un souhait, cela révélerait qu'il est réservé.
  def buyer_or_buyer_parent_on_secret_idea?
    return false if record.buyer_id.blank? || record.wish?

    record.buyer_id == user.id || child_of_user?(record.buyer_id)
  end

  # Vérifie si l'un des destinataires du cadeau est un enfant de l'utilisateur courant
  def child_is_recipient?
    GiftRecipient.joins(:user)
      .where(gift_idea_id: record.id)
      .where(users: { parent_id: user.id })
      .exists?
  end

  public

  # Méthode helper pour vérifier si un créateur peut créer pour un destinataire
  def self.can_create_for_recipient?(creator, recipient)
    # Autorisé si c'est soi-même
    return true if creator.id == recipient.id

    # Autorisé si on partage un groupe
    return true if creator.has_common_group_with?(recipient)

    # Autorisé si le créateur est le parent du destinataire
    return true if creator.can_access_as_parent?(recipient)

    # Autorisé si le destinataire est le parent du créateur (enfant crée pour parent)
    return true if recipient.can_access_as_parent?(creator)

    false
  end
end
