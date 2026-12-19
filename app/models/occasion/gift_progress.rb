# frozen_string_literal: true

# « Qui a son cadeau ? » pour une occasion, vu par une personne.
#
# Pour chaque personne à qui l'on offre : a-t-elle au moins un cadeau réservé ou acheté
# pour cette occasion ? La ligne du spectateur est masquée et exclue du décompte
# « X sur Y » : on ne lui révèle jamais si on lui a trouvé un cadeau.
class Occasion
  class GiftProgress
    Row = Struct.new(:user, :status)

    TAKEN_STATUSES = %w[reserved shared bought].freeze

    attr_reader :occasion, :viewer

    def initialize(occasion, viewer)
      @occasion = occasion
      @viewer = viewer
    end

    # Statuts : :found (cadeau trouvé), :reserved_by_you, :nothing_yet, :hidden (sa propre ligne).
    def rows
      @rows ||= recipients.map { |user| Row.new(user, status_for(user)) }
    end

    def found_count
      visible_rows.count { |row| row.status != :nothing_yet }
    end

    def total
      visible_rows.size
    end

    private

    def visible_rows
      rows.reject { |row| row.status == :hidden }
    end

    def recipients
      occasion.recipients.order(:name, :id).to_a
    end

    def status_for(user)
      return :hidden if user.id == viewer.id

      buyers = taken_buyer_ids_by_recipient[user.id]
      return :nothing_yet if buyers.nil?

      buyers.include?(viewer.id) ? :reserved_by_you : :found
    end

    # { recipient_id => [buyer_id, ...] } en une requête.
    def taken_buyer_ids_by_recipient
      @taken_buyer_ids_by_recipient ||=
        GiftRecipient.joins(:gift_idea)
                     .where(gift_ideas: { occasion_id: occasion.id, status: TAKEN_STATUSES })
                     .pluck(:user_id, 'gift_ideas.buyer_id')
                     .group_by(&:first)
                     .transform_values { |pairs| pairs.map(&:last) }
    end
  end
end
