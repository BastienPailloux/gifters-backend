# frozen_string_literal: true

module Api
  module V1
    # Tirage au sort d'une occasion (GIF-12). Chacun ne reçoit que sa cible (et celles de ses
    # enfants gérés) ; l'admin règle et lance le tirage, voit qu'il est fait, jamais les paires.
    # Hors du cercle : 404, comme une occasion inconnue.
    class SecretSantasController < BaseController
      before_action :set_occasion

      rescue_from Occasion::Draw::Error do |error|
        render json: { errors: [error.message], code: error.key.to_s }, status: :unprocessable_content
      end

      rescue_from ActiveRecord::RecordInvalid do |error|
        render json: { errors: error.record.errors.full_messages }, status: :unprocessable_content
      end

      # GET /api/v1/occasions/:occasion_id/secret_santa
      def show
        authorize @occasion, :show_secret_santa?
        render_secret_santa
      end

      # PATCH /api/v1/occasions/:occasion_id/secret_santa
      #   { enabled?, budget?, participant_ids?: [id], exclusions?: [{ user_id, excluded_user_id }] }
      def update
        authorize @occasion, :configure_secret_santa?
        @occasion.configure_secret_santa!(**configuration)
        render_secret_santa
      end

      # POST /api/v1/occasions/:occasion_id/secret_santa/draw : fait ou refait le tirage.
      def draw
        authorize @occasion, :draw?
        @occasion.draw!
        render_secret_santa
      end

      private

      def set_occasion
        @occasion = policy_scope(Occasion).find(params.expect(:occasion_id))
      end

      # Seules les clés envoyées changent (une liste vide est envoyée : elle vide la sélection).
      def configuration
        permitted = params.permit(:enabled, :budget, participant_ids: [], exclusions: %i[user_id excluded_user_id])
        {
          enabled: (boolean(permitted[:enabled]) if permitted.key?(:enabled)),
          budget: permitted.key?(:budget) ? permitted[:budget].presence : :unchanged,
          participant_ids: (Array(permitted[:participant_ids]) if params.key?(:participant_ids)),
          exclusions: (exclusion_pairs(permitted[:exclusions]) if params.key?(:exclusions))
        }
      end

      def boolean(value)
        ActiveModel::Type::Boolean.new.cast(value)
      end

      def exclusion_pairs(list)
        Array(list).map { |exclusion| [exclusion[:user_id], exclusion[:excluded_user_id]] }
      end

      def render_secret_santa
        @occasion.reload
        render json: { secretSanta: SecretSantaSerializer.new(@occasion, viewer: current_user).as_json }
      end
    end
  end
end
