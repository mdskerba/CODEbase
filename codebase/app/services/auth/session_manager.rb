module Auth
  # Issues, resolves and revokes server-side sessions (P0-1 AC 6).
  #
  # The browser holds a random token; the database holds only its SHA-256
  # digest. That means a database leak yields no usable session cookies, and
  # revocation is a real server-side act rather than a request that the client
  # please forget something.
  class SessionManager
    TOKEN_BYTES = 32

    class << self
      def start(person:, ip: nil, user_agent: nil)
        token = SecureRandom.urlsafe_base64(TOKEN_BYTES)
        now = Time.current

        session = Session.create!(
          person: person,
          token_digest: digest(token),
          ip: ip,
          user_agent: user_agent.to_s.first(255).presence,
          last_active_at: now,
          expires_at: now + Session::INACTIVITY_WINDOW
        )

        [ token, session ]
      end

      # Returns the Person, or nil. Sliding window: every resolved request pushes
      # the expiry back out, so the 30 days is genuinely 30 days of inactivity
      # rather than a hard 30-day cap on being signed in.
      def resolve(token)
        session = find_active(token)
        return nil if session.nil?

        # A suspended member holds a technically valid session; it must stop
        # working the moment an administrator acts (P0-10).
        return nil if session.person.suspended?

        session.touch_activity!
        session.person
      end

      def revoke(token)
        find(token)&.revoke!
      end

      def revoke_all_for(person)
        person.sessions.where(revoked_at: nil).update_all(revoked_at: Time.current)
      end

      def digest(token)
        Digest::SHA256.hexdigest(token.to_s)
      end

      private

      def find(token)
        return nil if token.blank?

        Session.find_by(token_digest: digest(token))
      end

      def find_active(token)
        session = find(token)
        return nil if session.nil? || !session.active?

        session
      end
    end
  end
end
