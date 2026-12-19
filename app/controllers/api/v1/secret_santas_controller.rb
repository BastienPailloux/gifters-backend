# frozen_string_literal: true

module Api
  module V1
    # Tirage au sort d'une occasion (GIF-12). Chacun ne reçoit que sa cible (et celles de ses
    # enfants gérés) ; l'admin règle et lance le tirage, voit qu'il est fait, jamais les paires.
    # Hors du cercle : 404, comme une occasion inconnue.
    class SecretSantasController < BaseController
      BOOLEANS = { true => true, 'true' => true, '1' => true, 1 => true,
                   false => false, 'false' => false, '0' => false, 0 => false }.freeze

      before_action :set_occasion

      rescue_from Occasion::Draw::Error do |error|
        render json: { errors: [error.message], code: error.key.to_s }, status: :unprocessable_content
      end

      # Paramètre de réglage mal formé
      class InvalidParameter < StandardError; end

      rescue_from InvalidParameter do |error|
        render json: { errors: [error.message], code: 'invalid_parameter' }, status: :unprocessable_content
      end

      rescue_from ActiveRecord::RecordInvalid do |error|
        render json: { errors: error.record.errors.full_messages, code: 'invalid' }, status: :unprocessable_content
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
      # Une valeur mal formée est refusée (422) plutôt qu'ignorée : ignorée, elle deviendrait une
      # liste vide et effacerait les réglages.
      def configuration
        {
          enabled: sent(:enabled) { |value| boolean_param(value) },
          budget: params.key?(:budget) ? budget_param(params[:budget]) : :unchanged,
          participant_ids: sent(:participant_ids) { |value| list_param(value) { |id| id_param(id) } },
          exclusions: sent(:exclusions) { |value| list_param(value) { |exclusion| exclusion_param(exclusion) } }
        }
      end

      # Valeur lue si la clé est envoyée, nil (rien ne change) sinon.
      def sent(key)
        yield params[key] if params.key?(key)
      end

      def boolean_param(value)
        BOOLEANS.fetch(value) { raise InvalidParameter, 'enabled must be true or false' }
      end

      def budget_param(value)
        return value.presence if value.nil? || value.is_a?(String) || value.is_a?(Numeric)

        raise InvalidParameter, 'budget must be a number'
      end

      def list_param(value, &)
        raise InvalidParameter, 'participant_ids and exclusions must be lists' unless value.is_a?(Array)

        value.map(&)
      end

      def id_param(value)
        return value if value.is_a?(Integer) && value.positive?
        return value.to_i if value.is_a?(String) && value.match?(/\A[1-9]\d*\z/)

        raise InvalidParameter, 'ids must be integers'
      end

      def exclusion_param(value)
        message = 'exclusions must be [{ user_id, excluded_user_id }]'
        raise InvalidParameter, message unless value.is_a?(ActionController::Parameters)

        [id_param(value[:user_id]), id_param(value[:excluded_user_id])]
      end

      def render_secret_santa
        @occasion.reload
        render json: { secretSanta: SecretSantaSerializer.new(@occasion, viewer: current_user).as_json }
      end
    end
  end
end
