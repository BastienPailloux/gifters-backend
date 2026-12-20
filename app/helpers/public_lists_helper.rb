# frozen_string_literal: true

module PublicListsHelper
  # A wish link is user input: only http(s) URLs may become an href (no javascript: and co).
  def safe_wish_url(link)
    link.to_s.strip.then { |url| url if url.match?(%r{\Ahttps?://}i) }
  end
end
