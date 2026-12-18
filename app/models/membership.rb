class Membership < ApplicationRecord
  belongs_to :user
  belongs_to :group

  # Constants
  ROLES = %w[member admin].freeze

  # Validations
  validates :role, presence: true, inclusion: { in: ROLES }
  validates :user_id, uniqueness: { scope: :group_id, message: "has already been taken for this group" }

  # Callbacks
  before_validation :set_default_role
  after_create :create_upcoming_birthday
  after_destroy :remove_upcoming_birthday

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

  def create_upcoming_birthday
    Occasion.ensure_birthday!(user, group_id) if user&.birthday
  end

  def remove_upcoming_birthday
    Occasion.remove_upcoming_birthdays!(user, group_id) if user
  end

  def set_default_role
    self.role ||= 'member'
  end
end
