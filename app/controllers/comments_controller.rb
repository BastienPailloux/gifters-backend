# frozen_string_literal: true

# Discussion sur un cadeau (GIF-11), derrière NEW_UI. La page est provisoire : la fiche cadeau
# (GIF-22) rendra Ruban::DiscussionComponent sous la bande secret. Qui ne doit pas voir la
# discussion (destinataire, parents d'un destinataire géré, hors du cercle) reçoit une 404,
# comme pour un cadeau inconnu. Les autres onglets reçoivent les messages par DiscussionChannel.
class CommentsController < ApplicationController
  before_action :authenticate_user!
  before_action :set_gift_idea

  def index; end

  def create
    @comment = @gift_idea.comments.build(user: current_user, body: params.dig(:comment, :body))

    if @comment.save
      respond_to do |format|
        format.turbo_stream { render turbo_stream: replace_form }
        format.html { redirect_to gift_idea_comments_path(@gift_idea) }
      end
    else
      respond_to do |format|
        format.turbo_stream { render turbo_stream: replace_form(@comment), status: :unprocessable_content }
        format.html { render :index, status: :unprocessable_content }
      end
    end
  end

  def destroy
    comment = @gift_idea.comments.find(params[:id])
    raise ActiveRecord::RecordNotFound unless CommentPolicy.new(current_user, comment).destroy?

    comment.destroy!
    respond_to do |format|
      format.turbo_stream { render turbo_stream: turbo_stream.remove(comment) }
      format.html { redirect_to gift_idea_comments_path(@gift_idea) }
    end
  end

  private

  def set_gift_idea
    @gift_idea = GiftIdea.find(params[:gift_idea_id])
    raise ActiveRecord::RecordNotFound unless CommentPolicy.new(current_user, Comment.new(gift_idea: @gift_idea)).index?
  end

  def replace_form(comment = nil)
    turbo_stream.replace(Ruban::CommentFormComponent.dom_id_for(@gift_idea),
                         Ruban::CommentFormComponent.new(gift_idea: @gift_idea, comment: comment))
  end
end
