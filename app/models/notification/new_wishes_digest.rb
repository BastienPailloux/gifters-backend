# frozen_string_literal: true

class Notification
  # Récapitulatif quotidien « Nouveaux souhaits dans mes cercles » (GIF-16), envoyé par
  # NewWishesDigestJob : les souhaits ajoutés depuis le précédent récapitulatif (un jour par
  # défaut, une semaine au plus), tels que la personne les voit dans « Dans tes cercles »
  # (Activity::Feed). Rien à dire, rien d'envoyé ; un seul récapitulatif par jour (clé datée).
  module NewWishesDigest
    KIND = 'new_wishes'
    DEFAULT_WINDOW = 1.day
    MAX_WINDOW = 7.days
    MAX_ENTRIES = 20

    def self.deliver_all!(now: Time.current)
      recipients.find_each { |user| deliver_to(user, now: now) }
    end

    # Membres d'un cercle, ou parents d'un profil géré qui en a un, qui veulent ce récapitulatif.
    def self.recipients
      members = Membership.select(:user_id)
      parents = User.where(account_type: 'managed', id: members).select(:parent_id)
      wanting = User.where(account_type: 'standard', notify_new_wishes: true).where.not(email: nil)
      wanting.where(id: members).or(wanting.where(id: parents))
    end

    def self.deliver_to(user, now:)
      since = window_start(user, now)
      return if entries(user, since: since, before: now).empty?

      Notification.deliver_once!(user: user, kind: KIND, key: "#{KIND}:#{now.to_date.iso8601}",
                                 data: { 'since' => since.iso8601, 'before' => now.iso8601 })
    end

    # Ce que le récapitulatif annonce, relu au moment de l'envoi (un souhait devenu invisible
    # entre-temps n'y est plus).
    def self.entries(user, since:, before:)
      Activity::Feed.new(user, since: since, before: before, verbs: %w[wish_added], limit: MAX_ENTRIES).entries
    end

    def self.window_start(user, now)
      previous = Notification.last_for(user, KIND)&.data&.dig('before')
      start = previous ? Time.zone.parse(previous) : now - DEFAULT_WINDOW
      [start, now - MAX_WINDOW].max
    end
  end
end
