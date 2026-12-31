# frozen_string_literal: true

# Message de la discussion d'un cadeau (GIF-11) : à plat, sans édition, supprimé par son auteur.
# Visible de qui voit le cadeau, jamais du destinataire ni des parents d'un destinataire géré
# (GiftIdea#discussion_visible_to?). Diffusé en direct (Turbo Streams, DiscussionChannel) et
# publié en `comment.created` pour les notifications « Messages sur les cadeaux que je suis »
# (GIF-16, Notification::Discussion, destinataires : #followers).
class Comment < ApplicationRecord
  MAX_LENGTH = 2000

  belongs_to :gift_idea
  belongs_to :user

  normalizes :body, with: ->(body) { body.strip }

  validates :body, presence: true, length: { maximum: MAX_LENGTH }
  validate :author_sees_the_discussion

  after_create_commit :broadcast_created
  after_create_commit -> { ActiveSupport::Notifications.instrument('comment.created', comment: self) }
  after_destroy_commit :broadcast_destroyed

  # Qui suit le cadeau (GiftIdea#discussion_followers), sauf l'auteur.
  def followers
    gift_idea.discussion_followers.reject { |follower| follower.id == user_id }
  end

  private

  def author_sees_the_discussion
    return if gift_idea.nil? || user.nil?

    errors.add(:user, :invalid) unless gift_idea.discussion_visible_to?(user)
  end

  def stream
    DiscussionChannel.stream_name(gift_idea_id)
  end

  def broadcast_created
    DiscussionChannel.broadcast_append_to(stream, target: Ruban::DiscussionComponent.list_id(gift_idea),
                                                  renderable: Ruban::CommentComponent.new(comment: self),
                                                  layout: false)
    broadcast_counter
  end

  def broadcast_destroyed
    DiscussionChannel.broadcast_remove_to(stream, target: self)
    broadcast_counter
  end

  def broadcast_counter
    DiscussionChannel.broadcast_update_to(stream, target: Ruban::DiscussionComponent.counter_id(gift_idea),
                                                  html: Ruban::DiscussionComponent.counter(gift_idea.comments.count))
  end
end
