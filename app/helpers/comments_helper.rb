# frozen_string_literal: true

module CommentsHelper
  # Secret band above a gift discussion: who does not see it. The parents of a managed
  # recipient do not see it either (GiftIdea#discussion_visible_to?), so they are named too:
  # « Léa et ses parents ne voient pas ce qui suit. »
  def discussion_hidden_from(gift_idea)
    recipients = gift_idea.recipients.sort_by(&:name)
    options = { count: recipients.size, names: recipients.map(&:name).to_sentence }

    if recipients.any?(&:managed?)
      t('comments.hidden_from_with_parents', **options)
    else
      t('comments.hidden_from', **options)
    end
  end
end
