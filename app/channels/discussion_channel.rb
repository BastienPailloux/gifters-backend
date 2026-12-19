# frozen_string_literal: true

# Live updates of a gift discussion (GIF-11). Not Turbo::StreamsChannel: its stream name is
# never signed, so the only way to listen is this channel, which checks that the listener
# sees the discussion (never the recipient nor the parents of a managed recipient) when
# subscribing, then again before transmitting each message: someone who becomes a recipient
# or leaves the circle stops receiving it at once, socket open or not.
class DiscussionChannel < ApplicationCable::Channel
  extend Turbo::Streams::Broadcasts
  extend Turbo::Streams::StreamName # stream_name_from, used by the broadcasts

  def self.stream_name(gift_idea_id)
    "discussion:#{gift_idea_id}"
  end

  def subscribed
    @gift_idea_id = GiftIdea.find_by(id: params[:gift_idea_id])&.id
    return reject unless still_visible?

    stream_from self.class.stream_name(@gift_idea_id), method(:relay), coder: ActiveSupport::JSON
  end

  private

  def relay(message)
    transmit(message) if still_visible?
  end

  # Fresh records each time: the connection keeps current_user (and its cached groups) for as
  # long as the socket is open.
  def still_visible?
    listener = User.find_by(id: current_user.id)
    listener.present? && GiftIdea.find_by(id: @gift_idea_id)&.discussion_visible_to?(listener)
  end
end
