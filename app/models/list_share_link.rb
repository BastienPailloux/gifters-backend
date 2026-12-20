# frozen_string_literal: true

# Revocable link to the wish list of a person, opened by a visitor without an account (GIF-14).
# At most one active link per owner: regenerating revokes the previous one.
class ListShareLink < ApplicationRecord
  belongs_to :owner, class_name: 'User'
  belongs_to :created_by, class_name: 'User'

  validates :token, presence: true, uniqueness: true
  validate :owner_is_not_guest

  before_validation :generate_token, on: :create

  scope :active, -> { where(revoked_at: nil) }

  def self.find_active(token)
    return if token.blank?

    active.find_by(token: token)
  end

  # The owner, or the parent of a managed profile, may open or renew the link.
  def self.manageable_by?(owner, user)
    return false if owner.nil? || user.nil?

    user == owner || (owner.managed? && owner.parent_id == user.id)
  end

  def active?
    revoked_at.nil?
  end

  def revoke!
    update!(revoked_at: Time.current) if active?
  end

  private

  def generate_token
    self.token ||= SecureRandom.urlsafe_base64(24)
  end

  def owner_is_not_guest
    errors.add(:owner, :invalid) if owner&.guest?
  end
end
