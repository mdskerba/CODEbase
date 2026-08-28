class SessionsController < ApplicationController
  allow_unauthenticated only: %i[new google_callback failure]

  # OmniAuth posts the callback back to us; it carries its own state parameter
  # and does not have our CSRF token.
  skip_forgery_protection only: :google_callback

  def new
    redirect_to root_path and return if signed_in?

    render inertia: "Auth/SignIn", props: {
      googleEnabled: self.class.google_configured?,
      hostedDomain: Auth::GoogleIdToken::ALLOWED_HOSTED_DOMAIN,
      devSignInEnabled: Rails.env.development?
    }
  end

  def google_callback
    result = Auth::GoogleIdToken.call(
      id_info: request.env.dig("omniauth.auth", "extra", "id_info"),
      client_id: self.class.google_client_id
    )

    return reject(result.reason) unless result.valid?

    identity = Identity.find_by(provider: "google_oauth2", uid: result.uid)

    if identity
      return reject(:suspended) if identity.person.suspended?

      identity.update(last_used_at: Time.current, hosted_domain: result.hosted_domain)
      sign_in!(identity.person)
      redirect_to root_path, notice: "Welcome back."
    else
      # Identity proven, but nothing is written yet: consent comes first.
      Auth::PendingIdentity.from_google(result).store(session)
      redirect_to onboarding_consent_path
    end
  end

  def failure
    redirect_to sign_in_path, alert: "Sign-in was cancelled or failed. Please try again."
  end

  def destroy
    sign_out!

    # Drop Inertia's cached page state too, so the Back button cannot redisplay
    # the previous member's directory results on a shared or library machine.
    redirect_to sign_in_path, notice: "You have been signed out.", inertia: { clear_history: true }
  end

  def self.google_client_id
    Rails.application.credentials.dig(:google, :client_id) || ENV["GOOGLE_CLIENT_ID"]
  end

  def self.google_client_secret
    Rails.application.credentials.dig(:google, :client_secret) || ENV["GOOGLE_CLIENT_SECRET"]
  end

  def self.google_configured?
    google_client_id.present? && google_client_secret.present?
  end

  private

  # Deliberately explains the domain rule, since a student signing in with a
  # personal Gmail by mistake is the common case and deserves a real answer
  # (P0-1 AC 2). Everything else stays vague — an attacker probing the endpoint
  # learns nothing about which claim failed.
  def reject(reason)
    message =
      case reason
      when :wrong_hosted_domain
        "CODEbase is for #{Auth::GoogleIdToken::ALLOWED_HOSTED_DOMAIN} accounts. " \
          "You appear to have signed in with a personal Google account. " \
          "If you have graduated and lost your university account, sign in with your linked personal email instead."
      when :suspended
        "This account is not available. Please contact the directory administrator."
      else
        "We could not verify that sign-in. Please try again."
      end

    Rails.logger.warn("[auth] google sign-in rejected: #{reason}")
    redirect_to sign_in_path, alert: message
  end
end
