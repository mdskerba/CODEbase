class ApplicationController < ActionController::Base
  allow_browser versions: :modern

  SESSION_COOKIE = :codebase_session

  # NG5: everything is behind auth. Controllers that are legitimately public —
  # sign-in, magic-link redemption, unsubscribe, the privacy notice — opt out
  # explicitly with `allow_unauthenticated`, and a request spec enumerates the
  # routing table to check that the public set is exactly what we intend.
  before_action :require_authentication

  inertia_share do
    {
      currentPerson: current_person && {
        id: current_person.id,
        fullName: current_person.full_name,
        status: current_person.status,
        isAdmin: current_person.admin?,
        isModerator: current_person.moderator?
      },
      flash: { notice: flash.notice, alert: flash.alert }.compact,
      # P0-7: at most one prompt, on any page. Shared rather than per-controller
      # so a member meets it wherever they happen to land after signing in.
      freshnessPrompt: freshness_prompt_payload
    }
  end

  class << self
    def allow_unauthenticated(**options)
      skip_before_action :require_authentication, **options
    end
  end

  private

  def freshness_prompt_payload
    return nil if current_person.nil?

    prompt = Retention::Freshness.new(current_person).prompt
    return nil if prompt.nil?

    {
      kind: prompt.kind,
      headline: prompt.headline,
      body: prompt.body,
      confirmLabel: prompt.confirm_label
    }
  end

  def current_person
    return @current_person if defined?(@current_person)

    @current_person = Auth::SessionManager.resolve(cookies.signed[SESSION_COOKIE])

    # Feeds the 36-month dormancy check (P0-9 retention). Written at most once a
    # day so an active member does not generate a write on every request.
    if @current_person && (@current_person.last_seen_at.nil? || @current_person.last_seen_at < 1.day.ago)
      @current_person.update_columns(last_seen_at: Time.current)
    end

    @current_person
  end
  helper_method :current_person

  def signed_in? = current_person.present?

  def require_authentication
    return if signed_in?

    redirect_to sign_in_path, alert: "Please sign in to continue."
  end

  def require_admin
    return if current_person&.admin?

    redirect_to root_path, alert: "You do not have access to that."
  end

  def sign_in!(person)
    token, = Auth::SessionManager.start(
      person: person,
      ip: request.remote_ip,
      user_agent: request.user_agent
    )

    cookies.signed[SESSION_COOKIE] = {
      value: token,
      httponly: true,
      secure: Rails.env.production?,
      same_site: :lax,
      expires: Session::INACTIVITY_WINDOW.from_now
    }

    @current_person = person
  end

  def sign_out!
    Auth::SessionManager.revoke(cookies.signed[SESSION_COOKIE])
    cookies.delete(SESSION_COOKIE)
    reset_session
    @current_person = nil
  end
end
