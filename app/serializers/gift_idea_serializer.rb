class GiftIdeaSerializer < ActiveModel::Serializer
  attributes :id, :title, :description, :price, :link, :image_url,
            :created_at, :updated_at, :created_by_id, :buyer_id,
            :desire_level, :group_gift_allowed, :note, :merchant,
            :price_is_approximate, :kind, :occasion_id

  # Souhait (créé par un destinataire ou son parent) vs idée secrète
  attribute :wish

  # Statut exposé avec les valeurs historiques (proposed/buying/bought) pour la SPA
  attribute :status

  # Attributs standardisés et simplifiés
  attribute :recipients
  attribute :group_name

  # Permissions calculées pour le frontend
  attribute :can_mark_as_buying
  attribute :can_mark_as_bought
  attribute :can_cancel_buying
  attribute :can_cancel_purchase

  # Associations
  belongs_to :created_by, serializer: UserSerializer
  belongs_to :buyer, serializer: UserSerializer, optional: true

  # Le destinataire ne doit jamais savoir que son souhait est réservé ou acheté, ni par qui :
  # statut « proposed », pas d'acheteur, aucune action d'achat.
  def status
    return 'proposed' if hidden_status?

    GiftIdea::LegacyStatus.to_legacy(object.status)
  end

  def buyer_id
    return nil if hidden_status?

    object.buyer_id
  end

  def buyer
    return nil if hidden_status?

    object.buyer
  end

  def wish
    object.wish?
  end

  # Définir l'attribut recipients pour retourner une liste simplifiée
  def recipients
    object.recipients.map do |recipient|
      {
        id: recipient.id,
        name: recipient.name
      }
    end
  end

  # Premier groupe commun entre le créateur et un destinataire. Calculé en Ruby pour
  # profiter du préchargement (created_by: :groups, recipients: :groups) de l'index.
  def group_name
    creator_group_ids = object.created_by&.groups&.map(&:id) || []

    object.recipients.each do |recipient|
      group = recipient.groups.find { |candidate| creator_group_ids.include?(candidate.id) }
      return group.name if group
    end

    "Aucun groupe commun"
  end

  # Permissions calculées basées sur les policies
  def can_mark_as_buying
    return false if current_user.nil? || hidden_status?
    GiftIdeaPolicy.new(current_user, object).mark_as_buying?
  end

  def can_mark_as_bought
    return false if current_user.nil? || hidden_status?
    GiftIdeaPolicy.new(current_user, object).mark_as_bought?
  end

  def can_cancel_buying
    return false if current_user.nil? || hidden_status?
    GiftIdeaPolicy.new(current_user, object).cancel_buying?
  end

  def can_cancel_purchase
    return false if current_user.nil? || hidden_status?
    GiftIdeaPolicy.new(current_user, object).cancel_purchase?
  end

  # Ces méthodes sont gardées pour compatibilité mais ne sont plus utilisées dans le frontend
  def for_user_name
    object.recipients.first&.name || "Aucun destinataire"
  end

  def created_by_name
    object.created_by&.name
  end

  private

  def current_user
    scope
  end

  def hidden_status?
    return @hidden_status if defined?(@hidden_status)

    @hidden_status = current_user.present? && object.hidden_status_for?(current_user)
  end
end
