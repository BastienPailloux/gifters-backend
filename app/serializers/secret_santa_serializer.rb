# frozen_string_literal: true

# Tirage au sort d'une occasion vu par `viewer` (GIF-12) : jamais les paires des autres. Les
# exclusions (couples…) ne sont données qu'à qui règle le tirage.
class SecretSantaSerializer
  include Rails.application.routes.url_helpers

  def initialize(occasion, viewer:)
    @occasion = occasion
    @viewer = viewer
    @policy = OccasionPolicy.new(viewer, occasion)
  end

  def as_json(*)
    data = state.merge(rights).merge(
      participants: @occasion.participants.order(:name).map { |user| person(user) },
      assignments: @occasion.secret_santa_assignments_for(@viewer).map { |row| assignment(row) }
    )
    data[:exclusions] = exclusions if @policy.configure_secret_santa?
    data
  end

  private

  def state
    { enabled: @occasion.secret_santa?, budget: @occasion.budget&.to_s, drawn: @occasion.drawn?,
      drawn_at: @occasion.drawn_at&.iso8601, past: @occasion.past? }
  end

  def rights
    { can_configure: @policy.configure_secret_santa?, can_draw: @policy.draw? && @occasion.drawable? }
  end

  def person(user)
    { id: user.id, name: user.name }
  end

  # « Voir » : la liste de souhaits de la cible.
  def assignment(row)
    { giver: person(row.giver), receiver: person(row.receiver),
      wishlist_path: api_v1_gift_ideas_path(for_user_id: row.receiver_id) }
  end

  def exclusions
    @occasion.secret_santa_exclusions.order(:user_id, :excluded_user_id).map do |e|
      { user_id: e.user_id, excluded_user_id: e.excluded_user_id }
    end
  end
end
