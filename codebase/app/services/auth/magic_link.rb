module Auth
  # Passwordless sign-in against a linked personal address — the credential that
  # survives graduation (P0-1 AC 4 and AC 5).
  #
  # Two properties matter beyond "it works":
  #
  #   * Requesting a link never reveals whether an address has an account. The
  #     membership list of this directory is itself personal data; an open
  #     "is X a member?" oracle would publish it to anyone who can send a form.
  #   * Links are single use and expire in 15 minutes, so a forwarded thread or
  #     an archived mailbox is not a standing credential.
  class MagicLink
    TOKEN_TTL = 15.minutes

    class << self
      # Always returns true. See the note above: the caller must not be able to
      # tell a hit from a miss, so neither the return value nor the response
      # may vary.
      def request(email:, ip: nil)
        identity = find_identity(email)

        if identity && !identity.person.suspended?
          AuthMailer.magic_link(identity, token: generate_token(identity), ip: ip).deliver_later
        end

        true
      end

      def generate_token(identity)
        identity.generate_token_for(:email_login)
      end

      # Returns the Person, or nil for anything expired, spent, tampered with,
      # or belonging to a suspended member.
      def redeem(token)
        return nil if token.blank?

        identity = Identity.find_by_token_for(:email_login, token)
        return nil if identity.nil?
        return nil if identity.person.suspended?

        identity.transaction do
          # Bumping the version is what makes the link single use: the token
          # embeds the old value, so it can never validate again.
          identity.increment!(:login_token_version)
          identity.update!(email_verified_at: identity.email_verified_at || Time.current,
            last_used_at: Time.current)
        end

        identity.person
      rescue ActiveSupport::MessageVerifier::InvalidSignature, ActiveSupport::MessageEncryptor::InvalidMessage
        nil
      end

      private

      def find_identity(email)
        normalized = email.to_s.strip.downcase
        return nil if normalized.blank?

        Identity.includes(:person).find_by(email: normalized)
      end
    end
  end
end
