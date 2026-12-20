# frozen_string_literal: true

module Ruban
  # One line of the « Dans tes cercles » feed (GIF-15): avatar, sentence, how long ago.
  # « Claire a ajouté 3 souhaits pour Noël · il y a 2 h ». Takes an Activity::Feed::Entry,
  # already filtered for the viewer.
  class ActivityComponent < ApplicationComponent
    def initialize(entry:)
      super()
      @entry = entry
    end

    def call
      tag.li(class: 'flex items-center gap-2.5 text-[15px] leading-[1.45]') do
        safe_join([render(AvatarComponent.new(name: @entry.actor.name, size: :md, decorative: true)),
                   tag.p(safe_join([sentence, ' · ', time]), class: 'min-w-0 flex-1')])
      end
    end

    private

    def sentence
      t("ruban.activity.#{key}", actor: tag.strong(@entry.actor.name), count: @entry.count,
                                 occasion: @entry.occasion&.display_title, gift: @entry.subject.try(:title),
                                 group: @entry.group&.name)
    end

    def key
      return "#{@entry.verb}_html" unless @entry.verb == 'wish_added'

      @entry.occasion ? 'wish_added_for_html' : 'wish_added_html'
    end

    def time
      tag.span(helpers.time_ago(@entry.at), class: 'text-[13px] text-encre-pale')
    end
  end
end
