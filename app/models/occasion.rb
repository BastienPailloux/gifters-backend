# frozen_string_literal: true

class Occasion < ApplicationRecord
  extend Occasion::Birthdays
  include Occasion::Draw
  include Occasion::DrawSettings

  KINDS = %w[christmas birthday wedding other].freeze
  CELEBRATED_KINDS = %w[birthday wedding].freeze

  belongs_to :group
  belongs_to :celebrated_user, class_name: 'User', optional: true
  has_many :occasion_participants, dependent: :destroy
  has_many :gift_ideas, dependent: :nullify
  has_many :notifications, as: :subject, dependent: :delete_all

  validates :kind, inclusion: { in: KINDS }
  validates :date, presence: true
  validates :title, presence: true, unless: :birthday?
  validates :celebrated_user, presence: true, if: :birthday?
  validates :budget, numericality: { greater_than_or_equal_to: 0 }, allow_nil: true
  validates :celebrated_user, absence: true, unless: -> { kind.in?(CELEBRATED_KINDS) }
  validate :celebrated_user_in_group

  scope :birthdays, -> { where(kind: 'birthday') }
  scope :upcoming, ->(from = Date.current) { where(date: from..).order(:date, :id) }
  # Cercles de l'utilisateur et de ses enfants gérés (même règle que OccasionPolicy::Scope).
  scope :for_user, lambda { |user|
    member_ids = User.where(id: user.id).or(User.where(parent_id: user.id)).select(:id)
    where(group_id: Membership.where(user_id: member_ids).select(:group_id))
  }

  # Prochaines occasions de l'utilisateur, tous cercles confondus (la plus proche en premier).
  def self.upcoming_for(user, from: Date.current)
    for_user(user).upcoming(from)
  end

  def self.next_for(user, from: Date.current)
    upcoming_for(user, from: from).first
  end

  def birthday?
    kind == 'birthday'
  end

  # Titre affiché : celui saisi, sinon « Anniversaire de Léa » (jamais l'année de naissance).
  def display_title
    return title if title.present?

    I18n.t("occasions.default_titles.#{kind}", name: celebrated_user&.name)
  end

  def days_until(from = Date.current)
    (date - from).to_i
  end

  # Membres du cercle qui participent : tout le cercle par défaut, ou la sélection faite.
  # Un membre qui a quitté le cercle n'en fait plus partie.
  def participants
    members = group.users
    return members if occasion_participants.empty?

    members.where(id: occasion_participants.select(:user_id))
  end

  # Personnes à qui l'on offre : la personne fêtée pour un anniversaire, sinon les participants.
  def recipients
    return User.where(id: celebrated_user_id) if celebrated_user_id

    participants
  end

  private

  def celebrated_user_in_group
    return if celebrated_user.nil? || group.nil?
    return if group.memberships.exists?(user_id: celebrated_user_id)

    errors.add(:celebrated_user, :not_a_member)
  end
end
