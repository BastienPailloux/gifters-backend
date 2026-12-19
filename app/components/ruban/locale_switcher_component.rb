# frozen_string_literal: true

module Ruban
  # Language of the interface (Français / English), as on the profile screen:
  # one submit button per language, so it works without JavaScript. Each
  # language is named in itself (autonym), the legend in the current locale.
  class LocaleSwitcherComponent < ApplicationComponent
    OPTION = 'inline-flex min-h-11 cursor-pointer items-center rounded-full border px-4 text-sm ' \
             'focus-visible:outline-3 focus-visible:outline-offset-2 focus-visible:outline-encre'
    CURRENT = 'border-encre bg-encre font-semibold text-papier'
    OTHER = 'border-trait bg-white font-medium text-encre hover:bg-kraft'

    def call
      helpers.form_with(url: helpers.locale_path, method: :patch) do
        tag.fieldset(class: 'flex flex-col gap-1.5') { safe_join([legend, options]) }
      end
    end

    private

    def legend
      tag.legend(t('ruban.locale_switcher.legend'), class: 'mb-1.5 text-[13px] font-semibold text-encre')
    end

    def options
      tag.div(safe_join(I18n.available_locales.map { |locale| option(locale) }), class: 'flex flex-wrap gap-2')
    end

    def option(locale)
      current = locale == I18n.locale
      tag.button(t("locales.#{locale}"), type: 'submit', name: 'locale', value: locale, lang: locale,
                                         'aria-pressed': current.to_s,
                                         class: class_names(OPTION, current ? CURRENT : OTHER))
    end
  end
end
