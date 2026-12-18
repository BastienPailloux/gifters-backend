# frozen_string_literal: true

# Anniversaires créés automatiquement chaque année depuis users.birthday,
# dans chaque cercle du membre.
class Occasion
  module Birthdays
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

    # Crée, pour chaque membre ayant une date de naissance, son prochain anniversaire
    # dans chacun de ses cercles. Idempotent.
    def sync_birthdays!(from: Date.current)
      Membership.joins(:user).where.not(users: { birthday: nil }).includes(:user).find_each do |membership|
        ensure_birthday!(membership.user, membership.group_id, from: from)
      end
    end

    def sync_birthdays_for!(user, from: Date.current)
      return if user.birthday.nil?

      user.memberships.pluck(:group_id).each { |group_id| ensure_birthday!(user, group_id, from: from) }
    end

    # INSERT … ON CONFLICT DO NOTHING : sûr en concurrence, même dans une transaction.
    def ensure_birthday!(user, group_id, from: Date.current)
      date = next_birthday_date(user.birthday, from: from)
      attrs = { group_id: group_id, celebrated_user_id: user.id, date: date, auto_generated: true, kind: 'birthday' }
      insert(attrs, unique_by: :index_occasions_auto_birthdays_unique) # rubocop:disable Rails/SkipsModelValidations
    end

    # Anniversaires automatiques à venir (passés conservés pour l'historique).
    def upcoming_auto_birthdays(user, from: Date.current)
      birthdays.where(celebrated_user_id: user.id, auto_generated: true).where(date: from..)
    end

    # Le membre quitte le cercle : son prochain anniversaire automatique y disparaît.
    def remove_upcoming_birthdays!(user, group_id, from: Date.current)
      upcoming_auto_birthdays(user, from: from).where(group_id: group_id).destroy_all
    end

    # La date de naissance change : on déplace l'anniversaire à venir (les cadeaux liés suivent),
    # ou on le supprime si la date est effacée.
    def reschedule_birthdays_for!(user, from: Date.current)
      upcoming = upcoming_auto_birthdays(user, from: from)
      return upcoming.destroy_all if user.birthday.nil?

      date = next_birthday_date(user.birthday, from: from)
      upcoming.find_each { |occasion| occasion.update!(date: date) }
      sync_birthdays_for!(user, from: from)
    end
  end
end
