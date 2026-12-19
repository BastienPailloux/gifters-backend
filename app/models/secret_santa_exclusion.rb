# frozen_string_literal: true

# Paire de membres qui ne peuvent pas se tirer au sort (couple…), dans un sens comme dans l'autre
# (GIF-12). Rangée : user_id < excluded_user_id, une seule ligne par paire.
class SecretSantaExclusion < ApplicationRecord
  belongs_to :occasion
  belongs_to :user
  belongs_to :excluded_user, class_name: 'User'

  scope :involving, ->(user) { where(user_id: user.id).or(where(excluded_user_id: user.id)) }

  before_validation :order_pair
  validates :excluded_user_id, uniqueness: { scope: %i[occasion_id user_id] }
  validate :distinct_members
  validate :members_of_circle

  def pair
    [user_id, excluded_user_id]
  end

  private

  def order_pair
    return if user_id.nil? || excluded_user_id.nil? || user_id < excluded_user_id

    self.user_id, self.excluded_user_id = excluded_user_id, user_id
  end

  def distinct_members
    errors.add(:excluded_user, :same_person) if user_id.present? && user_id == excluded_user_id
  end

  def members_of_circle
    return if occasion.nil?

    found = Membership.where(group_id: occasion.group_id, user_id: pair).distinct.count(:user_id)
    errors.add(:excluded_user, :not_a_member) if found < pair.uniq.size
  end
end
