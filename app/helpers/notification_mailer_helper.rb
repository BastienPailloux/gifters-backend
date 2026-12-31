# frozen_string_literal: true

# Récapitulatif des nouveaux souhaits (GIF-16) : une ligne par entrée d'Activity::Feed, comme dans
# « Dans tes cercles » (Ruban::ActivityComponent) : « Claire a ajouté 2 souhaits pour Noël ».
module NotificationMailerHelper
  def wish_entry_sentence(entry)
    key = entry.occasion ? 'ruban.activity.wish_added_for_html' : 'ruban.activity.wish_added_html'
    t(key, actor: tag.strong(entry.actor.name), count: entry.count, occasion: entry.occasion&.display_title)
  end
end
