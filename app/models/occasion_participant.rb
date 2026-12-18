# frozen_string_literal: true

class OccasionParticipant < ApplicationRecord
  belongs_to :occasion
  belongs_to :user

  validates :user_id, uniqueness: { scope: :occasion_id }
end
