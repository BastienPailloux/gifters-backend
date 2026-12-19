# frozen_string_literal: true

# Locale of the HTML UI, first available one of: the user's locale
# (users.locale), the `locale` cookie, the Accept-Language header, French.
# The JSON API does not use it (see Localization).
module LocalePreference
  DEFAULT = :fr

  # "en-US,en;q=0.9" → language "en", quality 0.9 (1 without q).
  ACCEPT_LANGUAGE_ENTRY = /\A\s*([a-z]{1,8})(?:-[a-z0-9]{1,8})*\s*(?:;\s*q\s*=\s*([01](?:\.\d{0,3})?))?\s*\z/i

  def self.resolve(user:, cookie:, accept_language:)
    available(user) || available(cookie) || from_accept_language(accept_language) || DEFAULT
  end

  # Available language with the highest quality, the header order breaking ties.
  def self.from_accept_language(header)
    preferences = header.to_s.split(',').each_with_index.filter_map { |entry, index| preference(entry, index) }
    preferences.min_by { |_locale, rank| rank }&.first
  end

  # [locale, rank] of one entry of the header, nil if unavailable or refused (q=0).
  def self.preference(entry, index)
    match = ACCEPT_LANGUAGE_ENTRY.match(entry)
    return unless match

    locale = available(match[1])
    quality = match[2] ? match[2].to_f : 1.0
    [locale, [-quality, index]] if locale && quality.positive?
  end
  private_class_method :preference

  def self.available(locale)
    I18n.available_locales.find { |available| available.to_s == locale.to_s.downcase }
  end
end
