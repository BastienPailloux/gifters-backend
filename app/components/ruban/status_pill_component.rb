# frozen_string_literal: true

module Ruban
  # Status of a gift: available, reserved by the viewer, shared (with a gauge
  # of the collected amount) or bought. Built on PillComponent.
  class StatusPillComponent < ApplicationComponent
    TONES = {
      available: :outline, reserved: :kraft, reserved_by_me: :ruban, shared: :beurre, bought: :sapin
    }.freeze

    def initialize(status:, collected: nil, goal: nil, size: :md)
      super()
      @status = status.to_sym
      @tone = TONES.fetch(@status) { raise ArgumentError, "unknown status: #{status}" }
      raise ArgumentError, 'a shared gift needs collected and goal amounts' if shared? && (collected.nil? || goal.nil?)

      @collected = collected
      @goal = goal
      @size = size
    end

    def call
      render(PillComponent.new(tone: @tone, size: @size).with_content(safe_join([label, *shared_details])))
    end

    private

    def shared?
      @status == :shared
    end

    def label
      t("ruban.status_pill.#{@status}")
    end

    def shared_details
      return [] unless shared?

      amounts = t('ruban.status_pill.amounts', collected: amount(@collected), goal: amount(@goal))
      [' · ', tag.span(amounts, class: 'tabular-nums'),
       render(ProgressBarComponent.new(value: @collected, max: @goal, tone: :encre, size: :xs))]
    end
  end
end
