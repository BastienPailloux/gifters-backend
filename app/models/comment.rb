# frozen_string_literal: true

# Message de la discussion d'un cadeau (GIF-11) : à plat, sans édition, supprimé par son auteur.
# Visible de qui voit le cadeau, jamais du destinataire ni des parents d'un destinataire géré
# (GiftIdea#discussion_visible_to?).
class Comment < ApplicationRecord
  MAX_LENGTH = 2000

  belongs_to :gift_idea
  belongs_to :user

  normalizes :body, with: ->(body) { body.strip }

  validates :body, presence: true, length: { maximum: MAX_LENGTH }
  validate :author_sees_the_discussion

  private

  def author_sees_the_discussion
    return if gift_idea.nil? || user.nil?

    errors.add(:user, :invalid) unless gift_idea.discussion_visible_to?(user)
  end
end
