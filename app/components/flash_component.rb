# frozen_string_literal: true

# Renders the flash messages of the request (Ruban::FlashComponent): top right
# on the web, as a banner at the top on mobile, where only the latest shows.
#
# A message is a string (its title) or a hash with string keys, as the
# session stores it:
#   flash[:notice] = { title: "C'est réservé", body: 'Elle ne le saura pas.',
#                      action: { label: 'Annuler', href: path } }
class FlashComponent < ApplicationComponent
  TONES = { 'notice' => :success, 'alert' => :error, 'reminder' => :reminder, 'info' => :info }.freeze

  REGION_CLASSES = 'fixed inset-x-2.5 top-3 z-50 flex flex-col gap-3 ' \
                   'sm:inset-x-auto sm:top-6 sm:right-6 sm:w-[400px]'

  # On mobile the latest message replaces the others, for good: an older one
  # must not come back once the latest is closed or expires.
  REPLACED_ON_MOBILE = 'max-sm:hidden'

  EMBEDDED_CLASSES = 'flex flex-col gap-3'

  # embedded: in the flow of its column (auth screens) instead of floating over the page.
  def initialize(flash:, embedded: false)
    super()
    # Insertion order: the last one set is the latest.
    @messages = flash.to_h.stringify_keys.select { |type, _| TONES.key?(type) }.compact_blank
    @embedded = embedded
  end

  def render?
    @messages.any?
  end

  def call
    # Temporary: Turbo does not cache it, so going back never replays a message.
    tag.div(class: @embedded ? EMBEDDED_CLASSES : REGION_CLASSES, data: { turbo_temporary: true }) do
      safe_join(@messages.each_with_index.map do |(type, message), index|
        render(message_component(TONES.fetch(type), message, classes: (REPLACED_ON_MOBILE if replaced?(index))))
      end)
    end
  end

  private

  def replaced?(index)
    !@embedded && index < @messages.size - 1
  end

  def message_component(tone, message, classes:)
    return Ruban::FlashComponent.new(tone: tone, title: message.to_s, classes: classes) unless message.is_a?(Hash)

    message = message.stringify_keys
    action = message['action'].to_h.stringify_keys
    Ruban::FlashComponent.new(tone: tone, title: message['title'], body: message['body'],
                              action_label: action['label'], action_href: action['href'], classes: classes)
  end
end
