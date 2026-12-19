# frozen_string_literal: true

# Discussion sur un cadeau (GIF-11) : lire et écrire = voir la discussion du cadeau
# (jamais le destinataire ni les parents d'un destinataire géré) ; supprimer = l'auteur,
# tant qu'il la voit encore. Pas d'édition.
class CommentPolicy < ApplicationPolicy
  def index?
    record.gift_idea.discussion_visible_to?(user)
  end

  alias create? index?

  def destroy?
    record.user_id == user.id && index?
  end
end
