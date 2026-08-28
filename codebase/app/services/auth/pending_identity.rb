module Auth
  # A verified credential belonging to someone who has not yet consented, and so
  # does not yet exist in our database.
  #
  # This is the mechanism behind P0-9 AC 1 ("no personal data is persisted before
  # granular consent is recorded"). A first-time Google sign-in proves who
  # someone is, but proving identity is not the same as agreeing to be listed —
  # participation is voluntary and enrolment must not imply membership. So the
  # verified claims wait here, in the encrypted session cookie, until consent is
  # given; if the person closes the tab instead, we have stored nothing.
  #
  # Note this is transient client-side state needed to complete a sign-up the
  # person is actively performing, not persistence to our systems.
  PendingIdentity = Struct.new(
    :provider, :uid, :email, :full_name, :avatar_url, :hosted_domain, :verified_at,
    keyword_init: true
  ) do
    SESSION_KEY = :pending_identity

    def self.from_google(result)
      new(
        provider: "google_oauth2",
        uid: result.uid,
        email: result.email,
        full_name: result.full_name,
        avatar_url: result.avatar_url,
        hosted_domain: result.hosted_domain,
        verified_at: Time.current.iso8601
      )
    end

    def self.load(session)
      data = session[SESSION_KEY]
      return nil if data.blank?

      new(**data.symbolize_keys)
    rescue ArgumentError
      nil
    end

    def store(session)
      session[SESSION_KEY] = to_h.stringify_keys
      self
    end

    def self.clear(session)
      session.delete(SESSION_KEY)
    end

    # Session cookies are long-lived; a half-finished sign-up should not be.
    def stale?
      return true if verified_at.blank?

      Time.iso8601(verified_at) < 1.hour.ago
    rescue ArgumentError
      true
    end

    def to_identity_attributes
      {
        provider: provider,
        uid: uid,
        email: email,
        hosted_domain: hosted_domain,
        email_verified_at: Time.current
      }
    end
  end
end
