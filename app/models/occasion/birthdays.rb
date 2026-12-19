# frozen_string_literal: true

# Anniversaires créés automatiquement chaque année depuis users.birthday,
# dans chaque cercle du membre.
#
# Concurrence : chaque synchronisation (job, adhésion, départ, changement de date) verrouille
# la ligne `users` du membre (FOR NO KEY UPDATE, compatible avec les clés étrangères qui la
# référencent), relit sa date de naissance et son adhésion, puis rapproche l'existant :
# l'anniversaire à venir est déplacé ou fusionné plutôt qu'inséré à l'aveugle.
class Occasion
  module Birthdays
    USER_LOCK = 'FOR NO KEY UPDATE'

    # 29 février → 28 février les années non bissextiles.
    def birthday_date_in(birthday, year)
      day = birthday.day
      day = 28 if birthday.month == 2 && day == 29 && !Date.leap?(year)
      Date.new(year, birthday.month, day)
    end

    def next_birthday_date(birthday, from: Date.current)
      date = birthday_date_in(birthday, from.year)
      date < from ? birthday_date_in(birthday, from.year + 1) : date
    end

    # Pour chaque membre ayant une date de naissance : son prochain anniversaire dans chacun
    # de ses cercles. Idempotent.
    def sync_birthdays!(from: Date.current)
      Membership.joins(:user).where.not(users: { birthday: nil }).in_batches.each_record do |membership|
        ensure_birthday!(membership.user_id, membership.group_id, from: from)
      end
    end

    # Un seul anniversaire automatique à venir, à la bonne date, dans ce cercle — ou aucun si
    # le membre n'y est plus ou n'a pas de date de naissance. Accepte un User ou un id.
    def ensure_birthday!(user, group_id, from: Date.current)
      transaction do
        user = User.lock(USER_LOCK).find_by(id: user.try(:id) || user)
        next if user.nil?

        upcoming = upcoming_auto_birthdays(user, from: from).where(group_id: group_id).order(:date, :id).to_a
        next upcoming.each(&:destroy!) unless celebrated_in?(user, group_id)

        reconcile!(upcoming, user, group_id, next_birthday_date(user.birthday, from: from))
      end
    end

    # Anniversaires automatiques à venir (passés conservés pour l'historique).
    def upcoming_auto_birthdays(user, from: Date.current)
      birthdays.where(celebrated_user_id: user.id, auto_generated: true).where(date: from..)
    end

    # Le membre quitte le cercle : son prochain anniversaire automatique y disparaît.
    def remove_upcoming_birthdays!(user, group_id, from: Date.current)
      ensure_birthday!(user, group_id, from: from)
    end

    # La date de naissance change : l'anniversaire à venir est déplacé (les cadeaux liés suivent),
    # ou supprimé si la date est effacée.
    def reschedule_birthdays_for!(user, from: Date.current)
      group_ids = user.memberships.pluck(:group_id) | upcoming_auto_birthdays(user, from: from).pluck(:group_id)
      group_ids.each { |group_id| ensure_birthday!(user, group_id, from: from) }
    end

    private

    def celebrated_in?(user, group_id)
      user.birthday.present? && Membership.exists?(user_id: user.id, group_id: group_id)
    end

    # Garde l'occasion déjà à la bonne date (sinon la plus proche) en la déplaçant, rattache à
    # elle les cadeaux des doublons puis supprime ceux-ci ; crée l'occasion s'il n'y en a aucune.
    def reconcile!(upcoming, user, group_id, date)
      keep = upcoming.find { |occasion| occasion.date == date } || upcoming.first
      if keep.nil?
        return create!(group_id: group_id, celebrated_user: user, date: date, kind: 'birthday', auto_generated: true)
      end

      (upcoming - [keep]).each do |duplicate|
        GiftIdea.where(occasion_id: duplicate.id).update_all(occasion_id: keep.id) # rubocop:disable Rails/SkipsModelValidations
        duplicate.destroy!
      end
      keep.update!(date: date) if keep.date != date
      keep
    end
  end
end
