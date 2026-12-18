# frozen_string_literal: true

class BirthdayOccasionsJob < ApplicationJob
  queue_as :default

  def perform
    Occasion.sync_birthdays!
  end
end
