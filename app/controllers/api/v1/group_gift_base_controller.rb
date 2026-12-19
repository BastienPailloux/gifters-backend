# frozen_string_literal: true

module Api
  module V1
    # Base des actions d'un cadeau à plusieurs (GIF-10). Le pot n'existe pas pour qui ne peut pas
    # y prendre part : destinataire, parents d'un destinataire géré, personne hors du cercle
    # reçoivent un 404, sans rien révéler.
    class GroupGiftBaseController < BaseController
      before_action :set_gift_idea

      rescue_from GiftIdea::InvalidTransition do |error|
        render json: { errors: [error.message] }, status: :unprocessable_content
      end

      # Déclaré après InvalidTransition (sa classe mère) : Rails essaie le dernier déclaré d'abord.
      rescue_from GiftIdea::GoalExceeded do |error|
        render json: { errors: ['Goal exceeded'], remaining: error.remaining.to_s }, status: :unprocessable_content
      end

      # Montant ou objectif qui n'est pas une valeur simple (hash, tableau)
      class InvalidParameter < StandardError; end

      rescue_from InvalidParameter do |error|
        render json: { errors: [error.message] }, status: :unprocessable_content
      end

      rescue_from ActiveRecord::RecordInvalid do |error|
        render json: { errors: error.record.errors.full_messages }, status: :unprocessable_content
      end

      private

      def set_gift_idea
        @gift_idea = GiftIdea.find(params.expect(:gift_idea_id))
        not_found unless @gift_idea.group_gift_member?(current_user)
      end

      # Valeur simple (chaîne ou nombre) d'un paramètre de montant ; nil si absent.
      def amount_param(key, required: false)
        value = params[key]
        raise ActionController::ParameterMissing, key if required && value.blank?
        return nil if value.blank?
        raise InvalidParameter, "#{key} must be a number" unless value.is_a?(String) || value.is_a?(Numeric)

        value
      end

      def render_gift_idea(status: :ok)
        @gift_idea.reload
        render json: { giftIdea: GiftIdeaSerializer.new(@gift_idea, scope: current_user).as_json }, status: status
      end
    end
  end
end
