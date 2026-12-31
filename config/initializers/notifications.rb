# frozen_string_literal: true

# Rappels et notifications (GIF-16) : les événements du domaine qui préviennent quelqu'un.
Rails.application.config.after_initialize do
  ActiveSupport::Notifications.subscribe('comment.created') do |*, payload|
    Notification::Discussion.comment_created(payload[:comment])
  end
end
