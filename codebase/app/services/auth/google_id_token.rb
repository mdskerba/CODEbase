module Auth
  # Verifies the claims of a Google ID token server-side.
  #
  # The rule this class exists to enforce (P0-1 AC 3): membership is decided by
  # the `hd` claim, never by the `email` claim. Anyone can create a Google
  # account whose email contains "code.berlin" — as a Gmail display address, on
  # a domain like code.berlin.attacker.com, or simply by claiming it in a
  # payload we did not verify. Only `hd` states which Google Workspace actually
  # authenticated the user, and it is only present when one did.
  #
  # The token's *signature* is verified upstream by omniauth-google-oauth2
  # (which is why `skip_jwt` must stay false). This class verifies the contents.
  class GoogleIdToken
    ALLOWED_HOSTED_DOMAIN = ENV.fetch("ALLOWED_HOSTED_DOMAIN", "code.berlin").freeze

    # Google mints tokens under both forms.
    ISSUERS = [ "accounts.google.com", "https://accounts.google.com" ].freeze

    Result = Struct.new(:valid, :reason, :uid, :email, :hosted_domain, :full_name, :avatar_url,
      keyword_init: true) do
      def valid? = valid
    end

    def self.call(id_info:, client_id:)
      new(id_info, client_id).call
    end

    def initialize(id_info, client_id)
      @claims = id_info.presence || {}
      @client_id = client_id
    end

    def call
      # Ordered from "this token was not minted for us at all" outwards. A wrong
      # audience or issuer is a more fundamental failure than a wrong domain,
      # and reporting it first makes misconfiguration easier to diagnose.
      reason = audience_problem || issuer_problem || expiry_problem ||
        subject_problem || hosted_domain_problem || email_problem

      return failure(reason) if reason

      Result.new(
        valid: true,
        uid: claims["sub"],
        email: claims["email"].to_s.strip.downcase,
        hosted_domain: claims["hd"].to_s.strip.downcase,
        full_name: claims["name"].presence,
        avatar_url: claims["picture"].presence
      )
    end

    private

    attr_reader :claims, :client_id

    def audience_problem
      :wrong_audience unless claims["aud"].present? && secure_compare(claims["aud"], client_id)
    end

    def issuer_problem
      :wrong_issuer unless ISSUERS.include?(claims["iss"])
    end

    def expiry_problem
      expiry = claims["exp"]
      return :expired if expiry.blank?

      :expired if Time.at(expiry.to_i) <= Time.current
    end

    def subject_problem
      :missing_subject if claims["sub"].blank?
    end

    # An exact, case-insensitive match on the whole claim. Never a suffix or
    # substring test: "code.berlin.attacker.com" ends with nothing useful, but
    # a careless `ends_with?("code.berlin")` would accept "notcode.berlin".
    def hosted_domain_problem
      domain = claims["hd"].to_s.strip
      :wrong_hosted_domain unless domain.casecmp(ALLOWED_HOSTED_DOMAIN).zero?
    end

    # Google sends a real boolean; some proxies stringify it. Accept only
    # affirmative values, so anything unexpected fails closed.
    def email_problem
      verified = claims["email_verified"]
      return :email_not_verified unless verified == true || verified.to_s == "true"

      :email_not_verified if claims["email"].blank?
    end

    def secure_compare(left, right)
      ActiveSupport::SecurityUtils.secure_compare(left.to_s, right.to_s)
    end

    def failure(reason)
      Result.new(valid: false, reason: reason)
    end
  end
end
