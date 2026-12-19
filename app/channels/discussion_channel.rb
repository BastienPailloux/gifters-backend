# frozen_string_literal: true

# Live updates of a gift discussion (GIF-11), in place of Turbo::StreamsChannel: on top of
# the signed stream name, each subscription checks that the listener sees the discussion
# (never the recipient nor the parents of a managed recipient), so a stream name kept from
# before becoming a recipient or leaving the circle gets nothing.
class DiscussionChannel < ApplicationCable::Channel
  extend Turbo::Streams::Broadcasts
  extend Turbo::Streams::StreamName
  include Turbo::Streams::StreamName::ClassMethods

  def subscribed
    gift_idea = GiftIdea.find_by(id: params[:gift_idea_id])
    stream_name = verified_stream_name_from_params

    if gift_idea && stream_name == stream_name_of(gift_idea) && gift_idea.discussion_visible_to?(current_user)
      stream_from stream_name
    else
      reject
    end
  end

  private

  # Name Turbo gives to the streamables [gift_idea, :comments] (Comment broadcasts to it).
  def stream_name_of(gift_idea)
    "#{gift_idea.to_gid_param}:comments"
  end
end
