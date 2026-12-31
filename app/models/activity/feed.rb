# frozen_string_literal: true

class Activity
  # Fil « Dans tes cercles » d'une personne (GIF-15) : ses activités visibles, de la plus récente
  # à la plus ancienne, les souhaits ajoutés par une même personne pour une même occasion
  # regroupés tant qu'ils se suivent à moins de WINDOW (« Claire a ajouté 3 souhaits pour Noël »).
  # Le regroupement se fait après le filtrage : un souhait caché n'est jamais compté.
  class Feed
    WINDOW = 6.hours
    HORIZON = 30.days
    # Activités lues au plus, avant regroupement.
    SCAN_LIMIT = 200

    Entry = Struct.new(:verb, :actor, :subjects, :group, :occasion, :at, keyword_init: true) do
      def count = subjects.size
      def subject = subjects.first
      # Instant de la plus ancienne activité du groupe, pour l'étendre de proche en proche.
      attr_accessor :oldest_at
    end

    # `since` / `before` : fenêtre [since, before[ (par défaut les HORIZON derniers jours) ; `verbs` :
    # les seuls types gardés. Le récapitulatif quotidien des nouveaux souhaits (GIF-16) s'en sert.
    def initialize(viewer, limit: 10, since: HORIZON.ago, before: nil, verbs: Activity::VERBS)
      @viewer = viewer
      @limit = limit
      @since = since
      @before = before
      @verbs = verbs
    end

    def entries
      @entries ||= group(activities).first(@limit)
    end

    private

    def activities
      records = Activity.visible_to(@viewer)
                        .where(verb: @verbs, created_at: @since...@before)
                        .order(created_at: :desc, id: :desc)
                        .limit(SCAN_LIMIT)
                        .includes(:actor, :group, :subject)
                        .to_a
      gifts = records.map(&:subject).grep(GiftIdea)
      ActiveRecord::Associations::Preloader.new(records: gifts, associations: { occasion: :celebrated_user }).call
      records
    end

    # Occasion nommée dans la phrase : seulement celle d'un cercle du spectateur (un souhait vu
    # par un autre cercle ne révèle pas le nom d'une occasion qui ne le concerne pas).
    def occasion_of(gift)
      occasion = gift.occasion
      occasion if occasion && viewer_group_ids.include?(occasion.group_id)
    end

    def viewer_group_ids
      @viewer_group_ids ||= Membership.where(user_id: @viewer.id).pluck(:group_id).to_set
    end

    def group(records)
      open = {}
      records.each_with_object([]) do |activity, entries|
        key = key_for(activity)
        if within_window?(open[key], activity)
          open[key].subjects << activity.subject
        else
          entries << (open[key] = new_entry(activity))
        end
        open[key].oldest_at = activity.created_at
      end
    end

    def within_window?(entry, activity)
      entry.present? && entry.oldest_at - activity.created_at <= WINDOW
    end

    # Seuls les souhaits se regroupent (par personne et occasion) ; le reste reste une ligne.
    def key_for(activity)
      return [activity.actor_id, activity.verb, occasion_of(activity.subject)&.id] if activity.verb == 'wish_added'

      [activity.id]
    end

    def new_entry(activity)
      Entry.new(verb: activity.verb, actor: activity.actor, subjects: [activity.subject], group: activity.group,
                occasion: (occasion_of(activity.subject) if activity.subject.is_a?(GiftIdea)), at: activity.created_at)
    end
  end
end
