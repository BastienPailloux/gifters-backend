# frozen_string_literal: true

module Api
  module V1
    # Lancer un cadeau à plusieurs, changer d'organisateur ou d'objectif.
    class GroupGiftsController < GroupGiftBaseController
      # POST /api/v1/gift_ideas/:gift_idea_id/group_gift { goal?, amount? }
      def create
        authorize @gift_idea, :start_group_gift?
        @gift_idea.start_group_gift!(current_user, goal: params[:goal], amount: params[:amount].presence)
        render_gift_idea(status: :created)
      end

      # PATCH /api/v1/gift_ideas/:gift_idea_id/group_gift { goal?, organizer_id? }
      def update
        authorize @gift_idea, :manage_group_gift?
        GiftIdea.transaction do
          @gift_idea.update_goal!(params[:goal]) if params[:goal].present?
          @gift_idea.change_organizer!(User.find(params.expect(:organizer_id))) if params[:organizer_id].present?
        end
        render_gift_idea
      end
    end
  end
end
