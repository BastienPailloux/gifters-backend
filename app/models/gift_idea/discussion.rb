# frozen_string_literal: true

class GiftIdea
  # Discussion sur un cadeau (GIF-11) : visible de qui voit le cadeau, jamais du destinataire
  # ni des parents d'un destinataire géré (même règle que le pot d'un cadeau à plusieurs).
  module Discussion
    extend ActiveSupport::Concern

    included do
      has_many :comments, -> { order(:created_at, :id) }, dependent: :delete_all, inverse_of: :gift_idea
    end

    def discussion_visible_to?(user)
      !group_gift_hidden_for?(user) && GiftIdeaPolicy.new(user, self).show?
    end
  end
end
