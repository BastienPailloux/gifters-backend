# frozen_string_literal: true

class GiftIdea
  # Compatibilité avec l'API historique (proposed/buying/bought) consommée par la SPA React.
  module LegacyStatus
    TO_LEGACY = {
      'available' => 'proposed',
      'reserved' => 'buying',
      'shared' => 'buying',
      'bought' => 'bought'
    }.freeze

    FROM_LEGACY = {
      'proposed' => %w[available],
      'buying' => %w[reserved shared],
      'bought' => %w[bought]
    }.freeze

    def self.to_legacy(status)
      TO_LEGACY.fetch(status.to_s, status)
    end

    # Accepte anciens et nouveaux noms ; inconnu -> [].
    def self.from_param(value)
      value = value.to_s
      return FROM_LEGACY[value] if FROM_LEGACY.key?(value)

      GiftIdea::STATUSES.include?(value) ? [value] : []
    end
  end
end
