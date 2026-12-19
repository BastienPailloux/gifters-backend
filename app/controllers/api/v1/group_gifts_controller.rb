# frozen_string_literal: true

module Api
  module V1
    # Lancer un cadeau à plusieurs, changer d'organisateur ou d'objectif.
    class GroupGiftsController < GroupGiftBaseController
      # POST /api/v1/gift_ideas/:gift_idea_id/group_gift { goal?, amount? }
      def create
        authorize @gift_idea, :start_group_gift?
        @gift_idea.start_group_gift!(current_user, goal: amount_param(:goal), amount: amount_param(:amount))
        render_gift_idea(status: :created)
      end

      # PATCH /api/v1/gift_ideas/:gift_idea_id/group_gift { goal?, organizer_id? }
      def update
        authorize @gift_idea, :manage_group_gift?
        goal = amount_param(:goal)
        GiftIdea.transaction do
          @gift_idea.update_goal!(goal, by: current_user) if goal
          if params[:organizer_id].present?
            @gift_idea.change_organizer!(User.find(params.expect(:organizer_id)), by: current_user)
          end
        end
        render_gift_idea
      end
    end
  end
end
