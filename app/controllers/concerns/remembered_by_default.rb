# frozen_string_literal: true

# Web sessions are always remembered: no "remember me" checkbox, the
# persistent cookie (Devise rememberable) keeps the Hotwire Native apps signed
# in between launches. The JSON API never gets it (stateless JWT).
module RememberedByDefault
  extend ActiveSupport::Concern

  include Devise::Controllers::Rememberable

  private

  def remember_signed_in(user)
    remember_me(user) if user.persisted? && user.errors.empty? && user.active_for_authentication?
  end
end
