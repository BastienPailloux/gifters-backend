# frozen_string_literal: true

class Occasion
  # Tirage au sort (Secret Santa) d'une occasion (GIF-12).
  #
  # L'admin du cercle l'active, choisit les participants (OccasionParticipant, aucun = tout le
  # cercle), le budget commun (`budget`) et les exclusions (SecretSantaExclusion), voir
  # Occasion::DrawSettings. Un parent et
  # son enfant géré ne se tirent jamais : le parent voit le tirage de son enfant. Chacun ne voit
  # que sa propre cible (et celles de ses enfants gérés) : l'admin voit `drawn?`, jamais les paires
  # des autres (s'il participe, il voit la sienne comme chacun).
  # Refaire le tirage est possible tant que l'occasion n'est pas passée ; les participants sont
  # prévenus par e-mail à chaque tirage. Changer les participants ou les exclusions, désactiver le
  # tirage ou le départ d'un participant du cercle annule le tirage : il faut le refaire.
  module Draw
    extend ActiveSupport::Concern

    # Tirage refusé ; `key` : disabled, past, not_enough_participants, impossible ou predictable.
    class Error < StandardError
      attr_reader :key

      def initialize(key)
        @key = key
        super(I18n.t("occasions.secret_santa.errors.#{key}"))
      end
    end

    included do
      has_many :secret_santa_exclusions, dependent: :delete_all
      has_many :secret_santa_assignments, dependent: :delete_all

      validates :secret_santa, absence: { message: :not_for_celebrated_kind }, if: -> { kind.in?(CELEBRATED_KINDS) }
    end

    class_methods do
      # Départ du cercle : les tirages à venir où le membre donnait ou recevait sont annulés (ceux
      # d'une occasion passée restent, ils ne pourraient pas être refaits), et ses exclusions
      # disparaissent. Chaque occasion à venir est verrouillée avant d'en lire le tirage, comme
      # dans draw! : un tirage en cours finit d'abord, puis il est vu et annulé.
      def cancel_draws_involving!(user, group_id)
        occasion_ids = where(group_id: group_id).select(:id)
        where(group_id: group_id, secret_santa: true, date: Date.current..).order(:id).lock.each do |occasion|
          occasion.cancel_draw! if occasion.secret_santa_assignments.involving(user).exists?
        end
        SecretSantaExclusion.involving(user).where(occasion_id: occasion_ids).delete_all
      end
    end

    def past?(today = Date.current)
      date < today
    end

    def drawn?
      drawn_at.present?
    end

    # Peut-on (re)faire le tirage maintenant ? (hors nombre de participants et exclusions)
    def drawable?
      secret_santa? && !past?
    end

    # Fait (ou refait) le tirage ; lève Draw::Error sans rien changer s'il est refusé.
    def draw!(random: Random.new)
      redraw = false
      with_lock do
        raise Error, :disabled unless secret_santa?
        raise Error, :past if past?

        redraw = drawn?
        store_pairs(compute_pairs(random))
      end
      notify_draw(redraw)
      self
    end

    def cancel_draw!
      transaction do
        SecretSantaAssignment.where(occasion_id: id).delete_all
        update!(drawn_at: nil)
      end
      secret_santa_assignments.reset
    end

    # Lignes du tirage que `viewer` peut voir : la sienne et celles de ses enfants gérés.
    def secret_santa_assignments_for(viewer)
      return SecretSantaAssignment.none unless drawn?

      givers = User.where(id: viewer.id).or(User.where(parent_id: viewer.id)).select(:id)
      secret_santa_assignments.where(giver_id: givers).includes(:giver, :receiver).order(:giver_id)
    end

    # Exclusions effectives : celles saisies, plus chaque paire parent / enfant géré participants.
    def secret_santa_exclusion_pairs(people = participants.to_a)
      ids = people.map(&:id)
      saved = secret_santa_exclusions.map(&:pair)
      family = people.filter_map { |p| [p.parent_id, p.id] if p.parent_id.in?(ids) }
      (saved + family).uniq
    end

    private

    def compute_pairs(random)
      people = participants.to_a
      SecretSanta::Derangement.call(people.map(&:id), exclusions: secret_santa_exclusion_pairs(people), random: random)
    rescue SecretSanta::Derangement::NotEnoughParticipants
      raise Error, :not_enough_participants
    rescue SecretSanta::Derangement::Impossible
      raise Error, :impossible
    rescue SecretSanta::Derangement::Predictable
      raise Error, :predictable
    end

    def store_pairs(pairs)
      SecretSantaAssignment.where(occasion_id: id).delete_all
      pairs.each do |giver_id, receiver_id|
        secret_santa_assignments.create!(giver_id: giver_id, receiver_id: receiver_id)
      end
      secret_santa_assignments.reset
      update!(drawn_at: Time.current)
    end

    # Chaque participant, ou le parent d'un participant géré, une seule fois.
    def notify_draw(redraw)
      ActiveSupport::Notifications.instrument('occasion.secret_santa_drawn', occasion: self, redraw: redraw)
      participants.includes(:parent).map(&:responsible_user).uniq.each do |user|
        SecretSantaMailer.drawn(self, user, redraw: redraw).deliver_later if user.email.present?
      end
    end
  end
end
