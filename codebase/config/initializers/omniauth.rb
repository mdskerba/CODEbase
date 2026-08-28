# Google Workspace sign-in (P0-1).
#
# The provider is only registered when credentials are actually configured, so
# the app boots and is fully usable via magic link before anyone has been
# through the Google Cloud console. `SessionsController` reflects the same
# condition, and the sign-in page hides the Google button when it is off.
Rails.application.config.middleware.use OmniAuth::Builder do
  client_id = Rails.application.credentials.dig(:google, :client_id) || ENV["GOOGLE_CLIENT_ID"]
  client_secret = Rails.application.credentials.dig(:google, :client_secret) || ENV["GOOGLE_CLIENT_SECRET"]

  if client_id.present? && client_secret.present?
    provider :google_oauth2, client_id, client_secret, {
      # A hint to Google's account chooser only. It is NOT a security control:
      # the `hd` claim is verified server-side in Auth::GoogleIdToken, because
      # this parameter is entirely under the client's control.
      hd: Auth::GoogleIdToken::ALLOWED_HOSTED_DOMAIN,

      scope: "email,profile",
      prompt: "select_account",

      # Must stay false. When false, the gem verifies the ID token's signature
      # and exposes the decoded claims as extra.id_info — which is the only
      # thing we are willing to make membership decisions from.
      skip_jwt: false,

      # We only need the identity, not offline access to anything.
      access_type: "online"
    }
  end
end

OmniAuth.config.allowed_request_methods = [ :post ]
OmniAuth.config.silence_get_warning = true

# Never render OmniAuth's own error page; route failures through our controller
# so the member sees an explanation rather than a stack trace.
OmniAuth.config.on_failure = proc { |env|
  SessionsController.action(:failure).call(env)
}
