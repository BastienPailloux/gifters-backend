# frozen_string_literal: true

module Ruban
  # Field "Écrire au groupe…" and "Envoyer" of a gift discussion (GIF-11). Replaced by the
  # server after each message: emptied when sent, with the error otherwise.
  class CommentFormComponent < ApplicationComponent
    # error: a message about the form itself (too many messages), else the errors of comment.
    def initialize(gift_idea:, comment: nil, error: nil)
      super()
      @gift_idea = gift_idea
      @comment = comment
      @error = error
    end

    def self.dom_id_for(gift_idea)
      ActionView::RecordIdentifier.dom_id(gift_idea, :comment_form)
    end

    def call
      helpers.form_with(url: helpers.gift_idea_comments_path(@gift_idea), id: self.class.dom_id_for(@gift_idea),
                        class: 'flex flex-col gap-1.5') do
        safe_join([tag.div(safe_join([label, field, submit]), class: 'flex gap-2'), error].compact)
      end
    end

    private

    def field_id
      "#{self.class.dom_id_for(@gift_idea)}_body"
    end

    def label
      label_tag(field_id, t('ruban.discussion.label'), class: 'sr-only')
    end

    def field
      render(InputComponent.new(name: 'comment[body]', id: field_id, value: kept_body,
                                placeholder: t('ruban.discussion.placeholder'), required: true,
                                maxlength: Comment::MAX_LENGTH, autocomplete: 'off',
                                'aria-invalid': (true if error_message),
                                'aria-describedby': ("#{field_id}_error" if error_message),
                                shape: :pill, class: 'flex-1'))
    end

    def submit
      render(ButtonComponent.new(variant: :ink, type: :submit).with_content(t('ruban.discussion.submit')))
    end

    def error
      tag.p(error_message, id: "#{field_id}_error", class: 'px-4 text-[13px] text-ruban-encre') if error_message
    end

    # The text is kept when the message was refused, never after it was sent.
    def kept_body
      @comment.body if @comment && error_message
    end

    def error_message
      @error || (@comment.errors.full_messages_for(:body).first if @comment)
    end
  end
end
