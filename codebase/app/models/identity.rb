# One way of proving you are a given Person. A Workspace Google account is one;
# a verified personal email is another. Both are equal citizens, which is the
# whole point — see P0-1 and the OQ-1 discussion.
class Identity < ApplicationRecord
  PROVIDERS = %w[google_oauth2 email_link].freeze

  # Emails are personal data, so they are encrypted at rest. Deterministic
  # because sign-in has to look an address up — a non-deterministic scheme
  # would make magic-link login a full table scan and decrypt.
  encrypts :email, deterministic: true

  enum :provider, PROVIDERS.index_by(&:itself), validate: true

  belongs_to :person

  normalizes :email, with: ->(value) { value.to_s.strip.downcase }

  validates :uid, presence: true, uniqueness: { scope: :provider }
  validates :email, presence: true, format: { with: URI::MailTo::EMAIL_REGEXP }

  scope :verified, -> { where.not(email_verified_at: nil) }

  # Single-use magic links: the token embeds this counter, so redeeming one
  # invalidates it and every other outstanding link for this address.
  generates_token_for :email_login, expires_in: Auth::MagicLink::TOKEN_TTL do
    "#{email}/#{login_token_version}"
  end

  # A Workspace credential is one where Google asserted a hosted domain we
  # accept — never one whose email merely ends in the right string.
  def workspace?
    provider == "google_oauth2" &&
      hosted_domain.present? &&
      hosted_domain.casecmp(Auth::GoogleIdToken::ALLOWED_HOSTED_DOMAIN).zero?
  end

  def verified? = email_verified_at.present?

  def mark_verified!
    update!(email_verified_at: Time.current) unless verified?
  end
end
