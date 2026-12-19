module Api
  module V1
    class GiftIdeasController < Api::V1::BaseController
      before_action :set_gift_idea, only: [:show, :update, :destroy, :mark_as_buying, :mark_as_bought, :cancel_purchase, :eligible_buyers]
      before_action :authorize_gift_idea

      # GET /api/v1/gift_ideas
      def index
        # Utiliser le scope Pundit pour récupérer les idées visibles par l'utilisateur
        @gift_ideas = policy_scope(GiftIdea)

        # Appliquer les filtres par statut si nécessaire
        if params[:status].present?
          # Convertir le paramètre en tableau (s'il ne l'est pas déjà)
          statuses = params[:status].is_a?(Array) ? params[:status] : [params[:status]].flatten

          # Accepte les anciens (proposed/buying/bought) et nouveaux statuts
          mapped = statuses.flat_map { |status| GiftIdea::LegacyStatus.from_param(status) }.uniq
          @gift_ideas = filter_by_status(@gift_ideas, mapped) if mapped.any?
        end

        # Ajouter des filtres pour limiter par utilisateur destinataire si demandé
        if params[:for_user_id].present?
          # Pour la compatibilité avec l'ancien format
          @gift_ideas = @gift_ideas.for_recipient(params[:for_user_id])
        elsif params[:recipient_id].present?
          @gift_ideas = @gift_ideas.for_recipient(params[:recipient_id])
        end

        # Ajouter un filtre pour limiter par créateur si demandé
        if params[:created_by_id].present?
          @gift_ideas = @gift_ideas.where(created_by_id: params[:created_by_id])
        end

        # Ajouter un filtre pour limiter par groupe si demandé
        if params[:group_id].present?
          group = Group.find_by(id: params[:group_id])
          # Vérifier si l'utilisateur ou un de ses enfants est membre du groupe
          user_or_child_is_member = group && (
            group.users.include?(current_user) ||
            Membership.exists?(
              group_id: group.id,
              user_id: User.where(parent_id: current_user.id).select(:id)
            )
          )

          if user_or_child_is_member
            @gift_ideas = @gift_ideas.for_group(params[:group_id])
          else
            # Si le groupe n'existe pas ou si ni l'utilisateur ni ses enfants ne sont membres, retourner une liste vide
            @gift_ideas = GiftIdea.none
          end
        end

        # Ajouter un filtre pour limiter par acheteur (buyer_id) si demandé
        if params[:buyer_id].present?
          buyer_id = params[:buyer_id].to_i
          # Le destinataire ne doit pas pouvoir deviner qui a réservé ses souhaits
          @gift_ideas = @gift_ideas.where.not(id: received_gift_idea_ids)
          # Ni l'organisateur des cadeaux à plusieurs de ses enfants gérés (pot caché)
          @gift_ideas = @gift_ideas.where.not(id: hidden_group_gift_ids)
          
          # Si le buyer_id est le current_user, inclure aussi les enfants comme acheteurs
          if buyer_id == current_user.id
            children_ids = User.where(parent_id: current_user.id).pluck(:id)
            all_buyer_ids = [current_user.id] + children_ids
            @gift_ideas = @gift_ideas.where(buyer_id: all_buyer_ids)
          else
            @gift_ideas = @gift_ideas.with_buyer(buyer_id)
          end
        end

        # Exclure les idées cadeaux dont l'utilisateur courant est destinataire si demandé
        if params[:exclude_own_wishlist].present? && params[:exclude_own_wishlist] == 'true'
          @gift_ideas = @gift_ideas.not_for_user(current_user)
        end

        # Précharger tout ce que le sérialiseur et les policies lisent (pas de N+1)
        @gift_ideas = @gift_ideas.includes(:buyer, contributions: :user, created_by: :groups, recipients: :groups)
        ActiveRecord::Associations::Preloader.new(records: [current_user], associations: [:children, :groups]).call

        # Sérialiser chaque idée de cadeau individuellement pour s'assurer que tous les attributs sont inclus
        serialized_gift_ideas = @gift_ideas.map do |gift|
          GiftIdeaSerializer.new(gift, scope: current_user).as_json
        end

        # Retourner les données sérialisées
        render json: { giftIdeas: serialized_gift_ideas }
      end

      # GET /api/v1/gift_ideas/:id
      def show
        render json: { giftIdea: GiftIdeaSerializer.new(@gift_idea, scope: current_user).as_json }
      end

      # POST /api/v1/gift_ideas
      def create
        @gift_idea = GiftIdea.new(gift_idea_params)
        # Assigner l'utilisateur courant comme créateur
        @gift_idea.created_by = current_user

        # Traiter les destinataires
        if params[:gift_idea][:recipient_ids].present?
          recipient_ids = params[:gift_idea][:recipient_ids]
          recipient_ids = [recipient_ids] unless recipient_ids.is_a?(Array)

          # Vérifier que tous les utilisateurs existent
          recipients = User.where(id: recipient_ids)
          if recipients.count != recipient_ids.uniq.count
            return render json: { errors: ["Some recipient users don't exist"] }, status: :unprocessable_entity
          end

          # Associer les destinataires
          @gift_idea.recipients = recipients
        end

        if @gift_idea.save
          render json: { giftIdea: GiftIdeaSerializer.new(@gift_idea, scope: current_user).as_json }, status: :created
        else
          render json: { errors: @gift_idea.errors.full_messages }, status: :unprocessable_entity
        end
      end

      # PUT /api/v1/gift_ideas/:id
      def update
        # Un destinataire qui se retirerait des destinataires verrait le vrai statut et
        # l'acheteur : il ne peut pas changer les destinataires, quel que soit le statut
        # (même refus partout, pour ne rien révéler).
        if recipients_change_forbidden?
          return render json: { errors: ["Recipients can't be changed by a recipient"] },
                        status: :unprocessable_entity
        end

        # L'organisateur ou un participant ne peut pas devenir destinataire du cadeau à plusieurs
        if group_gift_member_as_recipient?
          return render json: { errors: ["A group gift participant can't become a recipient"] },
                        status: :unprocessable_entity
        end

        if @gift_idea.update(gift_idea_params)
          render json: { giftIdea: GiftIdeaSerializer.new(@gift_idea, scope: current_user).as_json }
        else
          render json: { errors: @gift_idea.errors.full_messages }, status: :unprocessable_entity
        end
      end

      # DELETE /api/v1/gift_ideas/:id
      def destroy
        @gift_idea.destroy
        head :no_content
      end

      # PUT /api/v1/gift_ideas/:id/mark_as_buying
      def mark_as_buying
        # Déterminer qui achète : actor_id si fourni, sinon current_user
        buyer = if params[:actor_id].present?
          # Vérifier que c'est le current_user ou un de ses enfants
          actor = User.find_by(id: params[:actor_id])
          if actor && (actor.id == current_user.id || current_user.can_access_as_parent?(actor))
            actor
          else
            return render json: { errors: ['Invalid actor_id'] }, status: :forbidden
          end
        else
          current_user
        end

        if @gift_idea.mark_as_buying(buyer)
          render json: { giftIdea: GiftIdeaSerializer.new(@gift_idea, scope: current_user).as_json }
        else
          render json: { errors: @gift_idea.errors.full_messages }, status: :unprocessable_entity
        end
      end

      # PUT /api/v1/gift_ideas/:id/mark_as_bought
      def mark_as_bought
        # Conserver l'acheteur original
        if @gift_idea.mark_as_bought(by: current_user)
          render json: { giftIdea: GiftIdeaSerializer.new(@gift_idea, scope: current_user).as_json }
        else
          render json: { errors: @gift_idea.errors.full_messages }, status: :unprocessable_entity
        end
      end

      # PUT /api/v1/gift_ideas/:id/cancel_purchase
      def cancel_purchase
        if @gift_idea.cancel_purchase(by: current_user)
          render json: { giftIdea: GiftIdeaSerializer.new(@gift_idea, scope: current_user).as_json }
        else
          render json: { errors: @gift_idea.errors.full_messages }, status: :unprocessable_entity
        end
      end

      # GET /api/v1/gift_ideas/:id/eligible_buyers
      # Retourne la liste des comptes qui peuvent acheter ce cadeau
      def eligible_buyers
        recipients = @gift_idea.recipients
        recipient_ids = recipients.map(&:id)
        
        eligible = find_eligible_actors_for_recipients(recipients)
        
        # Exclure les acheteurs potentiels qui sont aussi destinataires du cadeau
        eligible = eligible.reject { |buyer| recipient_ids.include?(buyer.id) }

        render json: {
          eligibleBuyers: eligible.map { |buyer|
            {
              id: buyer.id,
              name: buyer.name,
              accountType: buyer.account_type
            }
          },
          needsSelection: eligible.count > 1
        }
      end

      private

      # Trouve les comptes (current_user + ses enfants) qui partagent un groupe avec TOUS les destinataires
      def find_eligible_actors_for_recipients(recipients)
        return [] if recipients.empty?

        # Charger current_user avec ses enfants et groupes (évite N+1)
        current_user_loaded = User.includes(:groups, children: :groups).find(current_user.id)
        potential_actors = [current_user_loaded] + current_user_loaded.children

        # Charger les groupes de tous les destinataires
        recipient_ids = recipients.map(&:id)
        recipients_loaded = User.includes(:groups).where(id: recipient_ids).to_a

        # Filtrer les acteurs qui partagent un groupe avec TOUS les destinataires
        potential_actors.select do |actor|
          recipients_loaded.all? do |recipient|
            actor_groups = actor.groups.map(&:id)
            recipient_groups = recipient.groups.map(&:id)
            (actor_groups & recipient_groups).any?
          end
        end
      end

      # Pour son destinataire, un souhait se comporte toujours comme « proposed » (disponible),
      # quel que soit son statut réel.
      def filter_by_status(scope, statuses)
        filtered = scope.where(status: statuses).where.not(id: received_gift_idea_ids)
        return filtered unless statuses.include?('available')

        filtered.or(scope.where(id: received_gift_idea_ids))
      end

      def recipients_change_forbidden?
        # Idem pour qui ne voit pas le pot d'un cadeau à plusieurs (parents d'un destinataire géré)
        hidden_pot = @gift_idea.group_gift? && @gift_idea.group_gift_hidden_for?(current_user)
        return false unless @gift_idea.hidden_status_for?(current_user) || hidden_pot
        return false unless params[:gift_idea].respond_to?(:key?) && params[:gift_idea].key?(:recipient_ids)

        requested = Array(params[:gift_idea][:recipient_ids]).compact_blank.map(&:to_i).uniq.sort
        requested != @gift_idea.recipient_ids.sort
      end

      def group_gift_member_as_recipient?
        return false unless @gift_idea.group_gift?
        return false unless params[:gift_idea].respond_to?(:key?) && params[:gift_idea].key?(:recipient_ids)

        requested = Array(params[:gift_idea][:recipient_ids]).compact_blank.map(&:to_i)
        members = [@gift_idea.buyer_id, *@gift_idea.contributions.pluck(:user_id)]
        requested.intersect?(members)
      end

      def hidden_group_gift_ids
        children_received = GiftRecipient.joins(:user)
                                         .where(users: { parent_id: current_user.id, account_type: 'managed' })
                                         .select(:gift_idea_id)
        GiftIdea.where.not(goal_amount: nil).where(id: children_received).select(:id)
      end

      def received_gift_idea_ids
        GiftRecipient.where(user_id: current_user.id).select(:gift_idea_id)
      end

      def set_gift_idea
        @gift_idea = GiftIdea.find_by(id: params[:id])
        unless @gift_idea
          render json: { error: "Gift idea not found" }, status: :not_found
          return false
        end
      end

      def gift_idea_params
        params.require(:gift_idea).permit(:title, :description, :link, :price, :image_url,
                                          :desire_level, :group_gift_allowed, :note, :merchant,
                                          :price_is_approximate, :kind, :occasion_id,
                                          recipient_ids: [])
      end

      def authorize_gift_idea
        case action_name
        when 'index', 'create'
          authorize GiftIdea
        when 'show', 'update', 'destroy'
          authorize @gift_idea
        when 'mark_as_buying', 'eligible_buyers'
          authorize @gift_idea, :mark_as_buying?
        when 'mark_as_bought'
          authorize @gift_idea, :mark_as_bought?
        when 'cancel_purchase'
          authorize @gift_idea, :cancel_purchase?
        end
      end
    end
  end
end
