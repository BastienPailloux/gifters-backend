# frozen_string_literal: true

# Discussion sur un cadeau (GIF-11), derrière NEW_UI. La page est provisoire : la fiche cadeau
# (GIF-22) rendra Ruban::DiscussionComponent sous la bande secret. Qui ne doit pas voir la
# discussion (destinataire, parents d'un destinataire géré, hors du cercle) reçoit une 404,
# comme pour un cadeau inconnu. Tous les onglets ouverts reçoivent les messages par
# DiscussionChannel (diffusés par Comment), la réponse ne fait que vider ou corriger le champ.
class CommentsController < ApplicationController
  before_action :authenticate_user!
  before_action :set_gift_idea
  # Per person, not per IP (a family often shares one): each message is broadcast to everyone.
  rate_limit to: 20, within: 1.minute, only: :create, by: -> { current_user.id }, with: -> { too_many_messages }

  def index; end

  def create
    @comment = @gift_idea.comments.build(user: current_user, body: params.expect(comment: [:body])[:body])
    saved = @comment.save

    respond_to do |format|
      format.turbo_stream do
        render turbo_stream: replace_form(saved ? nil : @comment), status: saved ? :ok : :unprocessable_content
      end
      format.html do
        saved ? redirect_to(gift_idea_comments_path(@gift_idea)) : render(:index, status: :unprocessable_content)
      end
    end
  end

  def destroy
    comment = own_comment
    comment.destroy!

    respond_to do |format|
      format.turbo_stream { render turbo_stream: turbo_stream.remove(comment) }
      format.html { redirect_to gift_idea_comments_path(@gift_idea) }
    end
  end

  private

  def set_gift_idea
    @gift_idea = GiftIdea.find(params.expect(:gift_idea_id))
    raise ActiveRecord::RecordNotFound unless CommentPolicy.new(current_user, Comment.new(gift_idea: @gift_idea)).index?
  end

  # Le message d'un autre est introuvable, comme un message d'un autre cadeau.
  def own_comment
    comment = @gift_idea.comments.find(params.expect(:id))
    raise ActiveRecord::RecordNotFound unless CommentPolicy.new(current_user, comment).destroy?

    comment
  end

  def replace_form(comment = nil, error: nil)
    turbo_stream.replace(Ruban::CommentFormComponent.dom_id_for(@gift_idea),
                         Ruban::CommentFormComponent.new(gift_idea: @gift_idea, comment: comment, error: error))
  end

  def too_many_messages
    error = t('comments.too_many')
    respond_to do |format|
      format.turbo_stream { render turbo_stream: replace_form(error: error), status: :too_many_requests }
      format.html do
        @form_error = error
        render :index, status: :too_many_requests
      end
    end
  end
end
