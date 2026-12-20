# frozen_string_literal: true

# Landing page of a signed in user. Placeholder until the dashboard screen
# (GIF-19); only routed when NewUi is enabled.
class DashboardsController < ApplicationController
  before_action :authenticate_user!

  def show
    # Tirages au sort à venir (GIF-12) : l'e-mail « Voir mon tirage » mène ici.
    @secret_santa_occasions = Occasion.upcoming_for(current_user).where(secret_santa: true).includes(:group)
    # Partage de la liste par lien (GIF-14) : moi, puis chaque profil géré.
    # Dans tes cercles (GIF-15) : ce qui s'est passé, filtré par visibilité.
    @activity_entries = Activity::Feed.new(current_user).entries
    @share_owners = [current_user] + current_user.children.managed.order(:name, :id)
  end
end
