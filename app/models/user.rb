# frozen_string_literal: true

class User < ApplicationRecord
  include Childrenable

  # Include default devise modules. Others available are:
  # :confirmable, :lockable, :timeoutable, :trackable and :omniauthable
  devise :database_authenticatable, :registerable,
         :recoverable, :rememberable, :validatable, :omniauthable, :confirmable,
         :jwt_authenticatable, jwt_revocation_strategy: JwtDenylist,
                               omniauth_providers: %i[google_oauth2 apple]

  # Password, Google / Apple, magic links and e-mail confirmation (after devise: overrides it)
  include SignInMethods
  # Rappels et notifications par e-mail (GIF-16)
  include NotificationPreferences

  has_many :memberships, dependent: :destroy
  has_many :groups, through: :memberships
  has_many :created_gift_ideas, class_name: 'GiftIdea', foreign_key: 'created_by_id', dependent: :destroy
  has_many :created_invitations, class_name: 'Invitation', foreign_key: 'created_by_id', dependent: :destroy

  # Relations pour les destinataires de cadeaux
  has_many :gift_recipients, dependent: :destroy
  has_many :received_gift_ideas, through: :gift_recipients, source: :gift_idea

  # Occasions
  has_many :celebrated_occasions, class_name: 'Occasion', foreign_key: 'celebrated_user_id',
                                  dependent: :destroy, inverse_of: :celebrated_user
  has_many :occasion_participants, dependent: :destroy

  # Cadeaux à plusieurs : engagements de la personne (GIF-10)
  has_many :contributions, dependent: :delete_all

  # Discussion sur les cadeaux (GIF-11)
  has_many :comments, dependent: :delete_all

  # Lien de partage de la liste, sans compte (GIF-14)
  has_many :list_share_links, foreign_key: :owner_id, inverse_of: :owner, dependent: :delete_all
  has_many :created_list_share_links, class_name: 'ListShareLink', foreign_key: :created_by_id,
                                      inverse_of: :created_by, dependent: :delete_all

  # Validations
  validates :name, presence: true
  validates :email, presence: true, uniqueness: true, format: { with: URI::MailTo::EMAIL_REGEXP }, if: :standard?
  validates :email, uniqueness: { allow_blank: true }, if: :managed?
  validates :password, presence: true, if: -> { standard? && password_required? }
  validates :account_type, presence: true, inclusion: { in: %w[standard managed guest] }
  validates :parent_id, presence: true, if: :managed?
  validates :parent_id, absence: true, if: -> { standard? || guest? }
  validates :contact_email, format: { with: URI::MailTo::EMAIL_REGEXP }, length: { maximum: 254 }, allow_blank: true
  # Typed by anyone on a public page (GIF-14), then shown to the circle.
  validates :name, length: { maximum: 50 }, if: :guest?

  # Callbacks
  before_validation :set_default_account_type
  after_update :reschedule_birthdays, if: :saved_change_to_birthday?
  # Avant la suppression des adhésions (prepend) : l'organisation passe à un autre participant
  before_destroy :leave_group_gifts, prepend: true

  # Methods
  # The most recent active share link of the list.
  def list_share_link
    list_share_links.active.order(created_at: :desc, id: :desc).first
  end

  # New link: the previous ones stop working. The owner row is locked so that two
  # concurrent regenerations leave a single active link.
  def regenerate_list_share_link!(by:)
    transaction do
      lock!
      revoke_active_list_share_links
      list_share_links.create!(created_by: by)
    end
  end

  def revoke_list_share_links!
    transaction do
      lock!
      revoke_active_list_share_links
    end
  end

  def managed?
    account_type == 'managed'
  end

  def guest?
    account_type == 'guest'
  end

  def standard?
    account_type.nil? || account_type == 'standard'
  end

  def common_groups_with(user)
    groups & user.groups
  end

  def has_common_group_with?(user)
    common_groups_with(user).any?
  end

  # Retourne les IDs des utilisateurs avec lesquels l'utilisateur partage un groupe
  # OU avec lesquels un de ses enfants partage un groupe
  # Inclut également les IDs des enfants managés (même sans groupes)
  def common_groups_with_users_ids
    # Récupérer les IDs des groupes de l'utilisateur
    group_ids = Membership.where(user_id: self.id).pluck(:group_id)

    # Récupérer les IDs des enfants
    children_ids = User.where(parent_id: self.id).pluck(:id)

    # Ajouter les IDs des groupes des enfants si il y en a
    if children_ids.any?
      children_group_ids = Membership
        .where(user_id: children_ids)
        .pluck(:group_id)
      group_ids = (group_ids + children_group_ids).uniq
    end

    # Si pas de groupes, retourner uniquement les IDs des enfants managés
    return children_ids if group_ids.empty?

    # Récupérer les utilisateurs partageant ces groupes, sauf soi-même
    user_ids_from_groups = User.joins(:memberships)
        .where(memberships: { group_id: group_ids })
        .where.not(id: self.id)
        .distinct
        .pluck(:id)

    # Combiner avec les enfants managés et éliminer les doublons
    (user_ids_from_groups + children_ids).uniq
  end

  # Méthode pour personnaliser les claims JWT
  def jwt_payload
    Rails.logger.info("User#jwt_payload - Générant payload pour utilisateur: #{id}, #{email}")

    payload = {
      user_id: id,
      email: email,
      name: name,
      jti: SecureRandom.uuid,
      exp: 24.hours.from_now.to_i
    }

    Rails.logger.info("User#jwt_payload - Payload généré: #{payload.inspect}")
    payload
  end

  # Méthodes pour la gestion de la newsletter
  def newsletter_subscription_changed?(new_status)
    # Conversion explicite en booléen pour garantir une comparaison cohérente
    converted_status = ActiveModel::Type::Boolean.new.cast(new_status)
    self.newsletter_subscription != converted_status
  end

  def update_brevo_subscription
    if self.newsletter_subscription
      # L'utilisateur s'est abonné
      response = BrevoService.subscribe_contact(self.email)
      unless response[:success]
        Rails.logger.error("User#update_brevo_subscription - Erreur lors de l'abonnement Brevo: #{response[:error]}")
      end
    else
      # L'utilisateur s'est désabonné
      response = BrevoService.unsubscribe_contact(self.email)
      unless response[:success]
        Rails.logger.error("User#update_brevo_subscription - Erreur lors du désabonnement Brevo: #{response[:error]}")
      end
    end
    response = { success: true } if response.nil?
    response
  end

  # Override de la méthode Devise pour désactiver l'authentification des comptes managed
  def active_for_authentication?
    super && standard?
  end

  def inactive_message
    managed? || guest? ? :account_managed : super
  end

  private

  # One timestamp for the batch, no callbacks on ListShareLink.
  def revoke_active_list_share_links
    list_share_links.active.update_all(revoked_at: Time.current, updated_at: Time.current) # rubocop:disable Rails/SkipsModelValidations
  end

  # Override des méthodes Devise pour désactiver les validations email/password pour les comptes managed
  def email_required?
    standard?
  end

  def email_changed?
    super && standard?
  end

  def will_save_change_to_email?
    super && standard?
  end

  def password_required?
    return false if managed? || guest?
    return false if persisted? && password.blank? && password_confirmation.blank?
    true
  end

  def leave_group_gifts
    GiftIdea.leave_group_gifts!(self, all: true)
  end

  def reschedule_birthdays
    Occasion.reschedule_birthdays_for!(self)
  end

  def set_default_account_type
    self.account_type ||= 'standard'
  end
end
