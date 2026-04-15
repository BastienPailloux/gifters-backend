# frozen_string_literal: true

module Tools
  module Users
    class SearchUsersTool < MCP::Tool
      description "Recherche des utilisateurs visibles par nom pour suggérer des destinataires. " \
                  "Recherche textuelle d'abord, puis vectorielle en fallback si aucun résultat."
      input_schema(
        properties: {
          query: {
            type: "string",
            description: "Nom ou fragment de nom à rechercher"
          }
        },
        required: ["query"]
      )
      output_schema(
        type: "object",
        properties: {
          users: {
            type: "array",
            items: {
              type: "object",
              properties: {
                id:           { type: "integer" },
                name:         { type: "string" },
                account_type: { type: "string" },
                connection:   { type: "string", enum: %w[direct via_child],
                                description: "How this user is visible: 'direct' means you share a group, 'via_child' means you share a group only through one of your managed children" }
              },
              required: %w[id name account_type connection]
            }
          }
        },
        required: %w[users]
      )

      class << self
        def authorize!(_user, _params) = true

        def call(server_context:, query:)
          user  = user_from_context(server_context)
          scope = UserPolicy::Scope.new(user, User).resolve
          q     = query.to_s.strip

          # 1. Fuzzy text search
          fuzzy_results = scope.where("name ILIKE ?", "%#{q}%").limit(10).to_a
          return respond(fuzzy_results, user) if fuzzy_results.any?

          # 2. Vector fallback
          begin
            query_vector   = MistralEmbeddingService.new.embed(q)
            vector_results = scope.where.not(embedding: nil)
                                  .nearest_neighbors(:embedding, query_vector, distance: "cosine")
                                  .limit(5)
                                  .to_a
            respond(vector_results, user)
          rescue StandardError
            respond([], user)
          end
        end

        private

        def user_from_context(server_context)
          user_id = server_context[:user_id] || server_context["user_id"]
          User.find(user_id)
        end

        def respond(users, current_user)
          direct_group_ids = Membership.where(user_id: current_user.id).pluck(:group_id).to_set
          data = users.map do |u|
            serialized = Serializers::UserSerializer.serialize_compact(u).transform_keys(&:to_s)
            user_group_ids = Membership.where(user_id: u.id).pluck(:group_id)
            connection = user_group_ids.any? { |gid| direct_group_ids.include?(gid) } ? "direct" : "via_child"
            serialized.merge("connection" => connection)
          end
          MCP::Tool::Response.new(
            [{ type: "text", text: data.to_json }],
            structured_content: { "users" => data }
          )
        end
      end
    end
  end
end
