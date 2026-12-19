# frozen_string_literal: true

class User < ApplicationRecord
  include Childrenable

  # Include default devise modules. Others available are:
  # :confirmable, :lockable, :timeoutable, :trackable and :omniauthable
  devise :database_authenticatable, :registerable,
         :recoverable, :rememberable, :validatable, :omniauthable, :confirmable,
         :jwt_authenticatable, jwt_revocation_strategy: JwtDenylist,
                               omniauth_providers: %i[google_oauth2 apple]

  # Social sign in (Google, Apple) and e-mail sign in links
  has_many :identities, dependent: :destroy
  has_many :magic_link_tokens, dependent: :delete_all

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

  # Validations
  validates :name, presence: true
  validates :email, presence: true, uniqueness: true, format: { with: URI::MailTo::EMAIL_REGEXP }, if: :standard?
  validates :email, uniqueness: { allow_blank: true }, if: :managed?
  validates :password, presence: true, if: -> { standard? && password_required? }
  validates :account_type, presence: true, inclusion: { in: %w[standard managed] }
  validates :parent_id, presence: true, if: :managed?
  validates :parent_id, absence: true, if: :standard?

  # Callbacks
  before_validation :set_default_account_type
  before_update :mark_password_set, if: :will_save_change_to_encrypted_password?
  before_update :unconfirm_on_email_change, if: :will_save_change_to_email?
  after_update :reschedule_birthdays, if: :saved_change_to_birthday?

  # Methods
  def managed?
    account_type == 'managed'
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

  # False for an account created through Google or Apple that never chose a
  # password: it signs in with its provider or a magic link. Such an account
  # gets a random password nobody knows (Devise rememberable salts the
  # remember cookie with it), replaced when the user chooses one.
  def password?
    password_set?
  end

  def self.new_without_password(**attributes)
    new(**attributes, password: Devise.friendly_token(32), password_set: false)
  end

  # A provider can be unlinked as long as another way to sign in remains.
  def can_unlink?(identity)
    password? || identities.where.not(id: identity.id).exists?
  end

  # A managed profile has no address of its own to confirm.
  def confirmation_required?
    standard? && super
  end

  # The reset link was received at this address: it proves it (saved with
  # the new password, nothing is saved if the password is invalid).
  def reset_password(new_password, new_password_confirmation)
    skip_confirmation! if new_password.present? && !confirmed?
    super
  end

  # Override de la méthode Devise pour désactiver l'authentification des comptes managed
  def active_for_authentication?
    super && standard?
  end

  def inactive_message
    managed? ? :account_managed : super
  end

  private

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
    return false if managed?
    return false if persisted? && password.blank? && password_confirmation.blank?
    true
  end

  def reschedule_birthdays
    Occasion.reschedule_birthdays_for!(self)
  end

  # The confirmation link only exists in the Rails UI (NEW_UI).
  def send_confirmation_notification?
    super && NewUi.enabled?
  end

  # The new address is not verified (reconfirmable is off, see devise.rb).
  def unconfirm_on_email_change
    self.confirmed_at = nil
  end

  def mark_password_set
    self.password_set = true
  end

  def set_default_account_type
    self.account_type ||= 'standard'
  end
end
