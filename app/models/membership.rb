class Membership < ApplicationRecord
  belongs_to :user
  belongs_to :group
  has_many :activities, as: :subject, dependent: :delete_all

  # Adhésion du créateur, à la création du cercle : il ne le « rejoint » pas (GIF-15). Dit par
  # le chemin de création, jamais déduit de l'ordre des adhésions (si la sienne échoue, le
  # premier invité doit quand même apparaître).
  attribute :founder, :boolean, default: false

  # Constants
  ROLES = %w[member admin].freeze

  # Validations
  validates :role, presence: true, inclusion: { in: ROLES }
  validates :user_id, uniqueness: { scope: :group_id, message: "has already been taken for this group" }

  # Callbacks
  before_validation :set_default_role
  after_create :create_upcoming_birthday
  after_create :record_member_joined, unless: :founder?
  after_destroy :remove_upcoming_birthday
  after_destroy :leave_unseen_group_gifts

  # Methods
  def admin?
    role == 'admin'
  end

  def user_name
    user&.name
  end

  def user_email
    user&.email
  end

  private

  # « Sophie a rejoint Les copains de Toulouse » (GIF-15) ; oublié s'il quitte le cercle.
  def record_member_joined
    Activity.record!(actor: user, verb: 'member_joined', subject: self, group: group)
  end

  def create_upcoming_birthday
    Occasion.ensure_birthday!(user, group_id) if user&.birthday
  end

  # Départ du cercle : son anniversaire à venir disparaît, et il sort des sélections de
  # participants (sinon elles se réactiveraient s'il revenait), et les tirages au sort où il
  # donnait ou recevait sont annulés (GIF-12).
  def remove_upcoming_birthday
    return unless user

    Occasion.remove_upcoming_birthdays!(user, group_id)
    OccasionParticipant.where(user_id: user_id, occasion_id: Occasion.where(group_id: group_id).select(:id)).delete_all
    Occasion.cancel_draws_involving!(user, group_id)
  end

  # Organisateur ou participant d'un cadeau à plusieurs qu'il ne voit plus (GIF-10).
  def leave_unseen_group_gifts
    GiftIdea.leave_group_gifts!(user) if user
  end

  def set_default_role
    self.role ||= 'member'
  end
end
