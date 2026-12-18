# frozen_string_literal: true

# Landing page of a signed in user. Placeholder until the dashboard screen
# (GIF-19); only routed when NewUi is enabled.
class DashboardsController < ApplicationController
  include FrenchLocale

  before_action :authenticate_user!

  def show; end
end
