# frozen_string_literal: true

class GiftIdea
  # Discussion sur un cadeau (GIF-11) : visible de qui voit le cadeau, jamais du destinataire
  # ni des parents d'un destinataire géré (même règle que le pot d'un cadeau à plusieurs).
  module Discussion
    extend ActiveSupport::Concern

    included do
      has_many :comments, -> { order(:created_at, :id) }, dependent: :delete_all, inverse_of: :gift_idea
      # Notifications « Messages sur les cadeaux que je suis » (GIF-16)
      has_many :notifications, as: :subject, dependent: :delete_all
    end

    def discussion_visible_to?(user)
      !group_gift_hidden_for?(user) && GiftIdeaPolicy.new(user, self).show?
    end

    # Qui suit le cadeau : son créateur, son acheteur (ou organisateur), les participants d'un
    # cadeau à plusieurs et ceux qui ont déjà écrit, sauf quiconque ne voit plus la discussion.
    def discussion_followers
      ids = [created_by_id, buyer_id, *contributions.pluck(:user_id), *comments.pluck(:user_id)].compact.uniq
      User.where(id: ids).select { |follower| discussion_visible_to?(follower) }
    end
  end
end
