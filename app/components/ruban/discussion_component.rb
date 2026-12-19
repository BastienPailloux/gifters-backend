# frozen_string_literal: true

module Ruban
  # "Discussion · 2" block of the gift page (GIF-11), under the secret band: messages from
  # oldest to newest, live (Turbo Streams on DiscussionChannel, which checks who listens),
  # and the field to write. Renders nothing for whoever must not see the discussion: the
  # recipient and the parents of a managed recipient (GiftIdea#discussion_visible_to?).
  #
  #   render Ruban::DiscussionComponent.new(gift_idea: @gift_idea, viewer: current_user)
  class DiscussionComponent < ApplicationComponent
    # comment / error: shown in the form (refused message, too many messages).
    def initialize(gift_idea:, viewer:, comment: nil, error: nil)
      super()
      @gift_idea = gift_idea
      @viewer = viewer
      @comment = comment
      @error = error
    end

    # Broadcast targets, shared with Comment.
    def self.list_id(gift_idea) = ActionView::RecordIdentifier.dom_id(gift_idea, :comments)
    def self.counter_id(gift_idea) = ActionView::RecordIdentifier.dom_id(gift_idea, :comments_count)

    # " · 2" after the title, nothing without messages.
    def self.counter(count)
      count.positive? ? " · #{count}" : ''
    end

    def render?
      @gift_idea.discussion_visible_to?(@viewer)
    end

    def call
      tag.section(id: dom_id(@gift_idea, :discussion),
                  class: 'flex max-w-[760px] flex-col gap-3.5 rounded-3xl border border-trait bg-white px-6 py-5',
                  data: { controller: 'discussion', discussion_viewer_id_value: @viewer.id }) do
        safe_join([stream, title, list, form])
      end
    end

    private

    def form
      render(CommentFormComponent.new(gift_idea: @gift_idea, comment: @comment, error: @error))
    end

    def comments
      @comments ||= @gift_idea.comments.includes(:user).to_a
    end

    # Like turbo_stream_from, without a signed stream name: DiscussionChannel authorizes.
    def stream
      tag.turbo_cable_stream_source(channel: DiscussionChannel.name, data: { gift_idea_id: @gift_idea.id })
    end

    def title
      tag.h2(class: 'font-display text-xl font-extrabold') do
        safe_join([t('ruban.discussion.title'),
                   tag.span(self.class.counter(comments.size), id: self.class.counter_id(@gift_idea))])
      end
    end

    # The empty state shows only while it is the list's only child (CSS `only:`), so the
    # broadcasts never have to remove or add it back.
    def list
      tag.ul(id: self.class.list_id(@gift_idea), class: 'flex flex-col gap-3.5') do
        safe_join([tag.li(t('ruban.discussion.empty'), class: 'hidden text-sm text-encre-pale only:block'),
                   *comments.map { |comment| render(CommentComponent.new(comment: comment)) }])
      end
    end
  end
end
