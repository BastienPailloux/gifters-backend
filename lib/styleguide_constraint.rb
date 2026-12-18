# frozen_string_literal: true

# Route constraint: the /styleguide page (Ruban design system) only exists in
# development and test, never in production.
module StyleguideConstraint
  def self.matches?(_request)
    Rails.env.local?
  end
end
