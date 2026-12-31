# frozen_string_literal: true

# Rappels et notifications (GIF-16) : journal de ce qui a été envoyé à qui. La clé (`key`), unique
# par personne, rend chaque envoi idempotent : un job qui repasse, ou deux jobs concurrents, ne
# prévient jamais deux fois. `data` garde de quoi reconstruire le message au moment de l'envoi
# (fenêtre d'un récapitulatif, messages d'une discussion) : le contenu est relu, et refiltré pour
# la personne, quand le canal le met en forme.
#
# Point d'extension « canal » : chaque notification enregistrée part par tous les `channels`
# (l'e-mail aujourd'hui, le push avec GIF-29) qui peuvent joindre la personne.
class Notification < ApplicationRecord
  # Type de notification → interrupteur de la personne (profil, « Rappels »).
  PREFERENCES = {
    'occasion_reminder' => :notify_occasion_reminders,
    'new_wishes' => :notify_new_wishes,
    'discussion' => :notify_discussions
  }.freeze
  KINDS = PREFERENCES.keys.freeze

  belongs_to :user
  belongs_to :subject, polymorphic: true, optional: true

  validates :kind, inclusion: { in: KINDS }
  validates :key, presence: true

  class_attribute :channels, default: [Notification::Channels::Email]

  # Enregistre puis envoie, une seule fois par personne et par clé ; nil si c'était déjà fait.
  # L'enregistrement passe avant l'envoi : au pire un message perdu, jamais un doublon.
  def self.deliver_once!(user:, kind:, key:, subject: nil, data: {})
    notification = transaction(requires_new: true) do
      create!(user: user, kind: kind, key: key, subject: subject, data: data)
    end
    channels.each { |channel| channel.deliver(notification) if channel.deliverable_to?(user) }
    notification
  rescue ActiveRecord::RecordNotUnique
    nil
  end

  # La personne veut-elle ce type de notification, et peut-on la joindre ? Un profil géré ou un
  # invité n'a pas de boîte : on ne le prévient jamais directement.
  def self.enabled_for?(user, kind)
    user.standard? && user.email.present? && user.public_send(PREFERENCES.fetch(kind))
  end

  # Dernière notification de ce type pour cette personne (et ce sujet).
  def self.last_for(user, kind, subject: nil)
    scope = where(user: user, kind: kind)
    scope = scope.where(subject: subject) if subject
    scope.order(created_at: :desc, id: :desc).first
  end
end
