# frozen_string_literal: true

module Ruban
  # Pot of a shared gift (GIF-10): "90 / 120 €", gauge, participants, who organizes, what is
  # left to fund and the share of the viewer. No online payment: it tracks commitments, i.e.
  # what each participant owes the organizer. Actions (Participer, Compléter seul…) as a slot.
  # Never render it for the recipient nor for the parents of a managed recipient
  # (GiftIdeaPolicy#show_group_gift?).
  #
  #   render Ruban::GroupGiftComponent.for(gift_idea, viewer: current_user) do |pot|
  #     pot.with_actions { ... }
  #   end
  class GroupGiftComponent < ApplicationComponent
    renders_one :actions

    # Rien n'est lu ni rendu pour qui ne doit pas voir le pot.
    def self.for(gift_idea, viewer:)
      return new(organizer: nil, goal: 0, contributions: [], visible: false) unless
        GiftIdeaPolicy.new(viewer, gift_idea).show_group_gift?

      new(organizer: gift_idea.organizer&.name,
          goal: gift_idea.goal_amount,
          contributions: gift_idea.contributions.map { |c| { name: c.user.name, amount: c.amount } },
          my_share: gift_idea.share_of(viewer))
    end

    def initialize(organizer:, goal:, contributions:, my_share: nil, visible: true)
      super()
      @visible = visible
      @organizer = organizer
      @goal = goal.to_d
      @contributions = contributions
      @collected = contributions.sum { |c| c[:amount].to_d }
      @my_share = my_share.to_d
    end

    def render?
      @visible
    end

    def call
      tag.section(class: 'flex flex-col gap-3 rounded-[20px] border border-trait bg-white p-4') do
        safe_join([header, gauge, summary, share, participants, reminder, actions_row].compact)
      end
    end

    private

    def header
      tag.div(class: 'flex items-baseline justify-between gap-3') do
        safe_join([tag.strong(t('ruban.group_gift.title'), class: 'text-[15px]'),
                   tag.span(t('ruban.status_pill.amounts', collected: amount(@collected), goal: amount(@goal)),
                            class: 'text-lg font-semibold tabular-nums')])
      end
    end

    def gauge
      render(ProgressBarComponent.new(value: @collected, max: @goal, label: t('ruban.group_gift.gauge')))
    end

    def summary
      tag.div(class: 'flex items-center gap-2.5') do
        safe_join([render(AvatarStackComponent.new(names: @contributions.pluck(:name))),
                   tag.span(status_line, class: 'text-sm text-encre-douce')])
      end
    end

    def status_line
      remaining = [@goal - @collected, 0].max
      rest = if remaining.zero?
               t('ruban.group_gift.funded')
             else
               t('ruban.group_gift.missing', amount: money(remaining))
             end
      [t('ruban.group_gift.organizer', name: @organizer), rest].join(' · ')
    end

    def share
      return unless @my_share.positive?

      tag.p(t('ruban.group_gift.my_share', amount: money(@my_share)), class: 'text-sm font-semibold tabular-nums')
    end

    def participants
      return if @contributions.empty?

      tag.ul(class: 'flex flex-col gap-1 text-sm') do
        safe_join(@contributions.map do |contribution|
          tag.li(class: 'flex justify-between gap-3') do
            safe_join([tag.span(contribution[:name]),
                       tag.span(money(contribution[:amount]), class: 'tabular-nums')], ' ')
          end
        end)
      end
    end

    def reminder
      tag.p(t('ruban.group_gift.reminder', name: @organizer), class: 'text-[13px] text-encre-douce')
    end

    def actions_row
      tag.div(actions, class: 'flex gap-2') if actions?
    end

    def money(value)
      t('ruban.amount', amount: amount(value))
    end
  end
end
