# frozen_string_literal: true

class Notification
  # « Messages sur les cadeaux que je suis » (GIF-16) : quand quelqu'un écrit sur un cadeau,
  # chacun de ses suiveurs (GiftIdea#discussion_followers : créateur, acheteur ou organisateur,
  # participants, auteurs précédents) reçoit les messages des autres arrivés depuis sa dernière
  # notification ou depuis son propre dernier message (il a lu ce à quoi il répondait).
  #
  # L'envoi attend DELAY après un message : une conversation animée part en un seul e-mail. La clé
  # porte le dernier message annoncé : un job qui repasse sans nouveau message n'envoie rien.
  module Discussion
    KIND = 'discussion'
    DELAY = 10.minutes

    # Abonné à `comment.created` (config/initializers/notifications.rb).
    def self.comment_created(comment)
      return unless NewUi.enabled?

      DiscussionNotificationsJob.set(wait: DELAY).perform_later(comment.gift_idea)
    end

    def self.deliver_all!(gift_idea)
      gift_idea.discussion_followers.each { |user| deliver_to(user, gift_idea) }
    end

    def self.deliver_to(user, gift_idea)
      return unless Notification.enabled_for?(user, KIND)

      after_id = read_up_to(user, gift_idea)
      last_id = unread(gift_idea, user, after_id).maximum(:id)
      return if last_id.nil?

      Notification.deliver_once!(user: user, kind: KIND, subject: gift_idea, key: "#{KIND}:#{gift_idea.id}:#{last_id}",
                                 data: { 'after_id' => after_id, 'last_id' => last_id })
    end

    # Messages annoncés, relus à l'envoi (un message supprimé entre-temps n'y est plus).
    def self.comments_for(notification)
      unread(notification.subject, notification.user, notification.data['after_id'])
        .where(id: ..notification.data['last_id']).includes(:user).to_a
    end

    def self.unread(gift_idea, user, after_id)
      gift_idea.comments.where(id: (after_id + 1)..).where.not(user_id: user.id)
    end

    # Dernier message déjà connu de la personne : annoncé, ou précédant sa propre réponse.
    def self.read_up_to(user, gift_idea)
      notified = Notification.last_for(user, KIND, subject: gift_idea)&.data&.dig('last_id')
      [notified, gift_idea.comments.where(user_id: user.id).maximum(:id), 0].compact.max
    end
  end
end
