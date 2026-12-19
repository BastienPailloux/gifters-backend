# frozen_string_literal: true

module Api
  module V1
    # Part de l'utilisateur courant dans un cadeau à plusieurs : participer, compléter, se retirer.
    class ContributionsController < GroupGiftBaseController
      # PUT /api/v1/gift_ideas/:gift_idea_id/contribution { amount }
      def update
        authorize @gift_idea, :contribute?
        @gift_idea.contribute!(current_user, amount_param(:amount, required: true))
        render_gift_idea
      end

      # POST /api/v1/gift_ideas/:gift_idea_id/contribution/complete
      def complete
        authorize @gift_idea, :complete?
        @gift_idea.complete!(current_user)
        render_gift_idea
      end

      # DELETE /api/v1/gift_ideas/:gift_idea_id/contribution
      def destroy
        authorize @gift_idea, :withdraw?
        @gift_idea.withdraw!(current_user)
        render_gift_idea
      end
    end
  end
end
