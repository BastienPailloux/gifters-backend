# frozen_string_literal: true

# Renders flash messages: notices as polite status messages, alerts as alerts.
class FlashComponent < ApplicationComponent
  STYLES = {
    'notice' => { role: 'status', classes: 'border-green-200 bg-green-50 text-green-800' },
    'alert' => { role: 'alert', classes: 'border-red-200 bg-red-50 text-red-800' }
  }.freeze

  # embedded: inside a column of its own (auth screens) instead of the page container.
  def initialize(flash:, embedded: false)
    super()
    @messages = flash.to_h.slice(*STYLES.keys).compact_blank
    @embedded = embedded
  end

  def render?
    @messages.any?
  end

  def call
    tag.div(class: @embedded ? 'space-y-2' : 'mx-auto max-w-5xl space-y-2 px-5 pt-4') do
      safe_join(@messages.map { |type, message| message_tag(type, message) })
    end
  end

  private

  def message_tag(type, message)
    style = STYLES.fetch(type)
    tag.div(message, role: style[:role], class: "rounded-md border px-4 py-3 text-sm #{style[:classes]}")
  end
end
