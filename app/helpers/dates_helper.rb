# frozen_string_literal: true

# Dates of the Ruban UI in the current locale (formats in
# config/locales/dates.*.yml, day and month names from rails-i18n).
module DatesHelper
  # "Jeudi 24 décembre" / "Thursday, December 24".
  def long_date(date)
    I18n.l(date.to_date, format: :weekday_day_month).upcase_first
  end

  # Compact relative time of an activity: "à l’instant", "il y a 5 min",
  # "il y a 2 h", "hier", "il y a 3 jours", then the date ("2 déc.").
  def time_ago(time, now: Time.current)
    elapsed = now - time
    elapsed < 1.day ? within_a_day(elapsed) : days_ago(time.to_date, now.to_date)
  end

  # Countdown to an occasion: "J-7", "Jour J"; nil once the date has passed.
  def days_left(date, today: Date.current)
    days = (date.to_date - today).to_i
    return if days.negative?

    days.zero? ? t('dates.days_left.today') : t('dates.days_left.count', count: days)
  end

  private

  def within_a_day(elapsed)
    if elapsed < 1.minute
      t('dates.time_ago.just_now')
    elsif elapsed < 1.hour
      t('dates.time_ago.minutes', count: (elapsed / 1.minute).floor)
    else
      t('dates.time_ago.hours', count: (elapsed / 1.hour).floor)
    end
  end

  def days_ago(date, today)
    days = (today - date).to_i
    return t('dates.time_ago.yesterday') if days <= 1
    return t('dates.time_ago.days', count: days) if days < 7

    I18n.l(date, format: date.year == today.year ? :day_month_short : :day_month_year_short)
  end
end
