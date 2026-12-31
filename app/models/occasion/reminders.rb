# frozen_string_literal: true

class Occasion
  # Rappels « Occasion dans 30 jours et 7 jours » (GIF-16), envoyés chaque jour par
  # OccasionRemindersJob. Chaque participant (le parent pour un enfant géré), sauf la personne
  # fêtée, reçoit un rappel par échéance ; la clé contient la date de l'occasion, si bien qu'une
  # occasion déplacée est rappelée de nouveau, et qu'un job qui repasse ne rappelle jamais deux fois.
  module Reminders
    OFFSETS = [30, 7].freeze
    # Un job manqué (panne, déploiement) est rattrapé tant que l'échéance date d'au plus 2 jours.
    CATCH_UP = 2

    def self.deliver_due!(today: Date.current)
      OFFSETS.each do |offset|
        due(offset, today).find_each { |occasion| remind(occasion, offset) }
      end
    end

    def self.due(offset, today)
      Occasion.where(date: (today + offset - CATCH_UP)..(today + offset)).includes(:group, :celebrated_user)
    end

    def self.remind(occasion, offset)
      recipients(occasion).each do |user|
        Notification.deliver_once!(user: user, kind: 'occasion_reminder', subject: occasion,
                                   key: "occasion_reminder:#{occasion.id}:#{occasion.date.iso8601}:#{offset}",
                                   data: { 'offset' => offset })
      end
    end

    def self.recipients(occasion)
      # Filtré après le passage au parent : la personne fêtée ne doit pas être prévenue par
      # l'intermédiaire de son enfant géré, membre du cercle.
      occasion.participants.includes(:parent).map(&:responsible_user).uniq
              .reject { |user| user.id == occasion.celebrated_user_id }
              .select { |user| Notification.enabled_for?(user, 'occasion_reminder') }
    end
  end
end
