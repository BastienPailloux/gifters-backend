# frozen_string_literal: true

class OccasionParticipant < ApplicationRecord
  belongs_to :occasion
  belongs_to :user

  validates :user_id, uniqueness: { scope: :occasion_id }
  validate :user_in_group

  private

  def user_in_group
    return if user.nil? || occasion.nil?
    return if Membership.exists?(user_id: user_id, group_id: occasion.group_id)

    errors.add(:user, :not_a_member)
  end
end
