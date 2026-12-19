class GiftIdea < ApplicationRecord
  belongs_to :created_by, class_name: 'User'
  belongs_to :buyer, class_name: 'User', optional: true
  belongs_to :occasion, optional: true

  # Relation many-to-many avec les destinataires
  has_many :gift_recipients, dependent: :destroy
  has_many :recipients, through: :gift_recipients, source: :user

  # Constants
  STATUSES = %w[available reserved shared bought].freeze
  DESIRE_LEVELS = %w[meh want really_want].freeze
  KINDS = %w[object experience].freeze

  # Validations
  validates :title, presence: true
  validates :link, format: { with: URI::regexp, message: "n'est pas une URL valide" }, allow_blank: true
  validates :price, numericality: { greater_than_or_equal_to: 0 }, allow_nil: true
  validates :status, presence: true, inclusion: { in: STATUSES }
  validates :desire_level, inclusion: { in: DESIRE_LEVELS }, allow_nil: true
  validates :kind, presence: true, inclusion: { in: KINDS }
  validate :creator_and_recipients_have_common_group
  validate :at_least_one_recipient
  validate :occasion_in_creator_groups

  # Callbacks
  before_validation :set_default_status
  before_validation :derive_merchant

  # Nom du marchand déduit d'un lien : hôte en minuscules sans « www. » initial.
  def self.merchant_from(link)
    return nil if link.blank?

    host = URI.parse(link.to_s.strip).host
    host.presence&.downcase&.delete_prefix('www.')
  rescue URI::InvalidURIError
    nil
  end

  # Scopes
  scope :available, -> { where(status: 'available') }
  scope :reserved, -> { where(status: 'reserved') }
  scope :shared, -> { where(status: 'shared') }
  scope :bought, -> { where(status: 'bought') }
  scope :for_recipient, ->(user_id) {
    joins(:recipients).where(gift_recipients: { user_id: user_id })
  }
  scope :created_by_user, ->(user) { where(created_by: user) }
  scope :created_by_children, ->(user) { where(created_by_id: User.where(parent_id: user.id).select(:id)) }
  scope :not_for_user, ->(user) {
    where.not(id: GiftRecipient.where(user_id: user.id).select(:gift_idea_id))
  }
  scope :for_children, ->(user) { where(id: GiftRecipient.where(user_id: User.where(parent_id: user.id).select(:id)).select(:gift_idea_id)) }
  scope :for_users_in_common_groups, ->(user) {
    # Cette requête trouve les idées de cadeaux où tous les destinataires ont un groupe commun avec l'utilisateur
    gift_idea_ids_with_recipient_count = GiftRecipient.group(:gift_idea_id).count

    # Pour chaque idée de cadeau, compter combien de destinataires ont un groupe commun avec l'utilisateur
    gift_idea_ids_with_common_group_count =
      GiftRecipient.joins("INNER JOIN memberships AS recipient_memberships ON gift_recipients.user_id = recipient_memberships.user_id")
                  .joins("INNER JOIN memberships AS user_memberships ON recipient_memberships.group_id = user_memberships.group_id")
                  .where("user_memberships.user_id = ?", user.id)
                  .select("gift_recipients.gift_idea_id, COUNT(DISTINCT gift_recipients.user_id) as recipient_count_with_common_group")
                  .group("gift_recipients.gift_idea_id")
                  .to_a
                  .map { |r| [r.gift_idea_id, r.recipient_count_with_common_group.to_i] }
                  .to_h

    # Trouver les idées de cadeaux où le nombre de destinataires avec un groupe commun
    # est égal au nombre total de destinataires
    gift_idea_ids = gift_idea_ids_with_recipient_count.keys.select do |gift_idea_id|
      total_recipients = gift_idea_ids_with_recipient_count[gift_idea_id]
      recipients_with_common_group = gift_idea_ids_with_common_group_count[gift_idea_id] || 0
      recipients_with_common_group == total_recipients
    end

    where(id: gift_idea_ids)
  }
  scope :bought_by_user, ->(user) { where(buyer: user) }

  # Scope pour filtrer par acheteur
  scope :with_buyer, ->(buyer_id) {
    # Si l'acheteur existe, retourner les cadeaux correspondants
    buyer_id.present? && User.exists?(buyer_id) ? where(buyer_id: buyer_id) : none
  }

  # Scope pour filtrer par groupe
  scope :for_group, ->(group_id) {
    group = Group.find_by(id: group_id)
    return none unless group

    # Cette requête trouve les idées de cadeaux où tous les destinataires sont dans le groupe
    gift_idea_ids_with_recipient_count = GiftRecipient.group(:gift_idea_id).count

    # Pour chaque idée de cadeau, compter combien de destinataires sont membres du groupe
    gift_idea_ids_with_group_membership_count =
      GiftRecipient.joins("INNER JOIN memberships ON gift_recipients.user_id = memberships.user_id")
                  .where("memberships.group_id = ?", group_id)
                  .select("gift_recipients.gift_idea_id, COUNT(DISTINCT gift_recipients.user_id) as recipient_count_in_group")
                  .group("gift_recipients.gift_idea_id")
                  .to_a
                  .map { |r| [r.gift_idea_id, r.recipient_count_in_group.to_i] }
                  .to_h

    # Trouver les idées de cadeaux où le nombre de destinataires membres du groupe
    # est égal au nombre total de destinataires
    gift_idea_ids = gift_idea_ids_with_recipient_count.keys.select do |gift_idea_id|
      total_recipients = gift_idea_ids_with_recipient_count[gift_idea_id]
      recipients_in_group = gift_idea_ids_with_group_membership_count[gift_idea_id] || 0
      recipients_in_group == total_recipients
    end

    where(id: gift_idea_ids)
  }

  # Scope principal pour les idées visibles par un utilisateur
  # Mirrors #visible_to? in SQL: recipients never see their gift; bought gifts are
  # only visible to their creator and buyer; otherwise creator or common groups.
  scope :visible_to_user, ->(user) {
    not_for_user(user).and(
      created_by_user(user)
        .or(where(status: 'bought', buyer_id: user.id))
        .or(for_users_in_common_groups(user).where.not(status: 'bought'))
    )
  }

  # Methods
  def mark_as_buying(user = nil)
    cols = { status: 'reserved' }
    cols[:buyer_id] = user.id if user
    update_columns(cols)
  end

  def mark_as_bought(user = nil)
    buyer_to_set = user || self.buyer
    update_columns(status: 'bought', buyer_id: buyer_to_set&.id)
  end

  # Annuler l'achat (en cours ou déjà marqué acheté) : remet le cadeau en "disponible" sans acheteur
  def cancel_purchase
    update_columns(status: 'available', buyer_id: nil)
  end

  def visible_to?(user)
    # Recipient rule is absolute — cannot see a gift intended for them
    return false if is_recipient?(user)

    if status == 'bought'
      return created_by_id == user.id || buyer_id == user.id
    end

    # Le créateur peut toujours voir ses propres cadeaux
    return true if created_by_id == user.id

    # Pour les autres utilisateurs, ils doivent avoir un groupe en commun avec tous les destinataires
    recipients.all? { |r| user.has_common_group_with?(r) }
  end

  # Vérifier si un utilisateur est destinataire de ce cadeau
  def is_recipient?(user)
    gift_recipients.exists?(user_id: user.id)
  end

  # Ajouter un destinataire
  def add_recipient(user)
    # Éviter les doublons
    return if recipients.include?(user)
    recipients << user
  end

  # Supprimer un destinataire
  def remove_recipient(user)
    gift_recipients.where(user_id: user.id).destroy_all
  end

  # Récupérer tous les destinataires
  def all_recipients
    recipients.to_a
  end

  private

  def creator_and_recipients_have_common_group
    # Utiliser la logique de la policy pour vérifier les autorisations
    recipients.each do |recipient|
      unless GiftIdeaPolicy.can_create_for_recipient?(created_by, recipient)
        errors.add(:recipients, "must all be in a common group with you or be a family member")
        return false
      end
    end

    true
  end

  def at_least_one_recipient
    if recipients.empty?
      errors.add(:base, "Gift idea must have at least one recipient")
    end
  end

  # « Toujours » = pas d'occasion. Sinon, l'occasion doit être celle d'un cercle du créateur
  # (ou d'un de ses enfants).
  def occasion_in_creator_groups
    return if occasion.nil? || created_by.nil?

    member_ids = [created_by.id] + User.where(parent_id: created_by.id).pluck(:id)
    return if Membership.exists?(group_id: occasion.group_id, user_id: member_ids)

    errors.add(:occasion, :not_in_common_group)
  end

  # Le marchand suit le lien, sauf s'il a été saisi à la main (différent de celui de l'ancien lien).
  def derive_merchant
    return unless link_changed?
    return unless merchant.blank? || merchant == self.class.merchant_from(link_was)

    self.merchant = self.class.merchant_from(link)
  end

  def set_default_status
    self.status ||= 'available'
  end
end
