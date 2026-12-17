# frozen_string_literal: true

# Feature switch for the new Rails + Hotwire UI ("Ruban").
#
# Disabled by default so the HTML routes stay hidden in production until the
# NEW_UI environment variable is set (e.g. NEW_UI=true). Also usable as a
# route constraint: `constraints(NewUi) { ... }`.
module NewUi
  TRUTHY_VALUES = %w[1 true yes on].freeze

  def self.enabled?
    TRUTHY_VALUES.include?(ENV.fetch('NEW_UI', '').strip.downcase)
  end

  def self.matches?(_request)
    enabled?
  end
end
