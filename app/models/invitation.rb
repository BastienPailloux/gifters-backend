# frozen_string_literal: true

# Invitation to join a circle (group). Two ways in:
# - the short link gifters.fr/i/<code> of the Rails UI (GIF-13): readable code like
#   k7p2-mx, valid 7 days, revocable and regenerated from the circle;
# - the token of the React UI (/invitation/join?token=…), kept until the switch (GIF-30).
# Either way an expired or revoked invitation can no longer be accepted.
class Invitation < ApplicationRecord
  ROLES = %w[member admin].freeze
  VALIDITY = 7.days
  # No 0 o 1 l i: the code is read on a screen or a QR code caption and typed by hand.
  CODE_ALPHABET = 'abcdefghjkmnpqrstuvwxyz23456789'
  CODE_FORMAT = /\A[#{CODE_ALPHABET}]{4}-[#{CODE_ALPHABET}]{2}\z/
  MAX_CODE_ATTEMPTS = 10

  belongs_to :group
  belongs_to :created_by, class_name: 'User'

  validates :token, presence: true, uniqueness: true
  validates :code, presence: true, uniqueness: true, format: { with: CODE_FORMAT }
  validates :role, presence: true, inclusion: { in: ROLES }
  validates :expires_at, presence: true

  before_validation :generate_token, :generate_code, :set_expiry, on: :create

  scope :active, -> { where(revoked_at: nil).where('invitations.expires_at > ?', Time.current) }
  # What the short link /i/<code> may resolve: member invitations only. A 6 character code
  # is far easier to guess than the token; an admin invitation stays reachable by token alone.
  scope :short_links, -> { where(role: 'member') }

  def self.generate_code
    chars = Array.new(6) { CODE_ALPHABET[SecureRandom.random_number(CODE_ALPHABET.size)] }.join
    "#{chars[0, 4]}-#{chars[4, 2]}"
  end

  # "K7P2MX", " k7p2 mx " and "k7p2-mx" are the same code.
  def self.normalize_code(raw)
    chars = raw.to_s.downcase.gsub(/[^a-z0-9]/, '')
    "#{chars[0, 4]}-#{chars[4..]}" if chars.size == 6
  end

  def self.from_code(raw)
    code = normalize_code(raw)
    find_by(code: code) if code
  end

  def active?
    !revoked? && !expired?
  end

  def expired?
    expires_at <= Time.current
  end

  def revoked?
    revoked_at.present?
  end

  def revoke!
    update!(revoked_at: Time.current) unless revoked?
  end

  # Who is asked for a new link once this one expired: its author while still in the
  # circle, else an admin of the circle.
  def renewal_contact
    group.users.include?(created_by) ? created_by : (group.admin_users.first || created_by)
  end

  # Link of the React UI (API), until the switch (GIF-30).
  def invitation_url
    frontend_host = ENV['FRONTEND_URL'] || case Rails.env
                                            when 'production'
                                              'https://gifters.fr'
                                            when 'staging'
                                              'https://staging.gifters.fr'
                                            else
                                              'http://localhost:5173'
                                            end

    "#{frontend_host}/invitation/join?token=#{CGI.escape(token)}"
  end

  private

  def generate_token
    self.token ||= SecureRandom.urlsafe_base64(16)
  end

  def generate_code
    return if code.present?

    MAX_CODE_ATTEMPTS.times do
      self.code = self.class.generate_code
      return unless self.class.exists?(code: code)
    end
  end

  def set_expiry
    self.expires_at ||= VALIDITY.from_now
  end
end
