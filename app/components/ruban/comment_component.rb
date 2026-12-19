# frozen_string_literal: true

module Ruban
  # One message of a gift discussion (GIF-11): avatar, author, how long ago, message.
  # Also broadcast to every viewer (Turbo Streams), so it never depends on who looks at it:
  # the delete button stays hidden until the `discussion` Stimulus controller sees that the
  # viewer is the author (the server still checks CommentPolicy#destroy?).
  class CommentComponent < ApplicationComponent
    def initialize(comment:)
      super()
      @comment = comment
    end

    def call
      tag.li(id: dom_id(@comment), class: 'flex gap-2.5 text-[15px] leading-[1.45]') do
        safe_join([render(AvatarComponent.new(name: author, size: :md, decorative: true)),
                   tag.div(safe_join([header, body]), class: 'min-w-0 flex-1')])
      end
    end

    private

    def author
      @comment.user.name
    end

    def header
      tag.div(class: 'flex items-baseline gap-2') do
        safe_join([tag.strong(author),
                   tag.span(helpers.time_ago(@comment.created_at), class: 'text-[13px] text-encre-pale'),
                   delete_button])
      end
    end

    def body
      helpers.simple_format(h(@comment.body), { class: 'break-words' }, sanitize: false)
    end

    # No authenticity token in the form: the same HTML is broadcast to everyone; Turbo sends
    # the viewer's own token in the X-CSRF-Token header.
    def delete_button
      helpers.button_to(t('ruban.discussion.delete'),
                        helpers.gift_idea_comment_path(@comment.gift_idea_id, @comment),
                        method: :delete, authenticity_token: false,
                        form: { class: 'ml-auto', data: { turbo_confirm: t('ruban.discussion.confirm_delete') } },
                        class: 'cursor-pointer text-[13px] text-encre-pale hover:text-ruban',
                        hidden: true, data: { discussion_target: 'delete', author_id: @comment.user_id })
    end
  end
end
