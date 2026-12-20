# frozen_string_literal: true

# Journal « Dans tes cercles » (GIF-15) : qui (`actor`) a fait quoi (`verb`) sur quoi (`subject`,
# polymorphe), dans quel cercle (`group`, celui de l'occasion pour un cadeau, nul pour « Toujours »).
# Écrit par les actions du domaine (ajout d'un souhait, participation à un cadeau à plusieurs,
# arrivée dans un cercle) ; lu par `visible_to` puis regroupé par `Activity::Feed`.
#
# La visibilité est recalculée à chaque lecture, jamais figée à l'écriture : un cadeau qui
# change de destinataires, de statut ou de cercle suit les règles de GiftIdea::Visibility.
class Activity < ApplicationRecord
  VERBS = %w[wish_added group_gift_joined member_joined].freeze

  belongs_to :actor, class_name: 'User'
  belongs_to :subject, polymorphic: true
  belongs_to :group, optional: true

  validates :verb, inclusion: { in: VERBS }

  # Ce que `viewer` peut voir : jamais ses propres actions, et un événement sur un cadeau
  # seulement s'il voit ce cadeau sans en être destinataire (ni, pour un pot, parent d'un
  # destinataire géré) : le destinataire ne lit jamais « Marc participe à ton cadeau ».
  scope :visible_to, lambda { |viewer|
    by_others = where.not(actor_id: viewer.id)
    on_gifts = by_others.where(subject_type: 'GiftIdea', subject_id: gifts_seen_by(viewer))

    on_gifts.where(verb: 'wish_added', subject_id: GiftIdea.wishes.select(:id))
            .or(on_gifts.where(verb: 'group_gift_joined')
                        .where.not(subject_id: gifts_of_managed_children_of(viewer))
                        .where(<<~SQL.squish))
                          EXISTS (SELECT 1 FROM contributions
                                  WHERE contributions.gift_idea_id = activities.subject_id
                                    AND contributions.user_id = activities.actor_id)
                        SQL
            .or(by_others.where(verb: 'member_joined', subject_type: 'Membership',
                                group_id: Membership.where(user_id: viewer.id).select(:group_id)))
  }

  def self.record!(actor:, verb:, subject:, group: nil)
    create!(actor: actor, verb: verb, subject: subject, group: group)
  end

  # Cadeaux que `viewer` voit, sauf ceux dont il est destinataire (même un souhait pour lui).
  def self.gifts_seen_by(viewer)
    GiftIdea.visible_to_user(viewer).not_for_user(viewer).select(:id)
  end

  def self.gifts_of_managed_children_of(viewer)
    GiftRecipient.joins(:user).where(users: { parent_id: viewer.id, account_type: 'managed' }).select(:gift_idea_id)
  end
end
