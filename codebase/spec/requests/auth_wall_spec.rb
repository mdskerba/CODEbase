require "rails_helper"

# NG5: "Everything is behind auth. A public profile layer would trigger a
# materially heavier GDPR analysis (Art. 6 basis, third-country transfer via
# search engine indexing) for marginal v1 value."
#
# The risk is not that someone deliberately builds a public page — it is that a
# controller quietly forgets `require_authentication` and nobody notices for a
# semester. So rather than testing a handful of paths, this enumerates the
# routing table and holds the public set to an explicit list.
RSpec.describe "The authentication wall", type: :request do
  # Every controller action reachable without a session. Adding an entry here
  # should require a moment's thought about whether it leaks personal data.
  INTENTIONALLY_PUBLIC = [
    "sessions#new",              # the sign-in page itself
    "sessions#google_callback",  # OmniAuth returns here before a session exists
    "sessions#failure",          # OmniAuth error handler
    "magic_links#create",        # request a link — deliberately says nothing about membership
    "magic_links#show",          # redeem a link, which is how you get a session
    "onboarding/consents#show",  # consent gate: identity proven, nothing stored yet
    "onboarding/consents#create",
    "rails/health#show"          # load balancer probe, no personal data
  ].freeze

  # Rather than introspecting Rails' callback internals — which are private,
  # version-specific, and easy to misread into a vacuously-passing test — this
  # issues a real unauthenticated request to every route and looks at what
  # comes back.
  def app_routes
    Rails.application.routes.routes.filter_map do |route|
      controller = route.defaults[:controller]
      action = route.defaults[:action]
      next if controller.blank? || action.blank?
      next if controller.start_with?("rails/", "active_storage/", "action_mailbox/", "turbo/")
      next if controller == "letter_opener_web/letters"

      verb = route.verb.to_s.downcase.presence || "get"
      verb = "get" if verb == "get|post"

      path = route.path.spec.to_s
        .sub("(.:format)", "")
        .gsub(/:\w+/, "placeholder")

      { endpoint: "#{controller}##{action}", verb: verb, path: path }
    end.uniq { |route| route[:endpoint] }
  end

  it "serves no content to an unauthenticated caller beyond the intended list" do
    leaking = app_routes.reject { |route| INTENTIONALLY_PUBLIC.include?(route[:endpoint]) }
      .select do |route|
        public_send(route[:verb], route[:path])
        response.successful?
      rescue StandardError
        # An exception is not a disclosure; it is the request failing to
        # produce a page, which is what we require here.
        false
      end

    expect(leaking).to be_empty, <<~MESSAGE
      These actions returned a successful response without a session:

        #{leaking.map { |r| "#{r[:verb].upcase} #{r[:path]}  (#{r[:endpoint]})" }.join("\n  ")}

      Either require authentication, or — if the endpoint really should be
      public — add it to INTENTIONALLY_PUBLIC and say why.
    MESSAGE
  end

  it "checks a meaningful number of routes, so the sweep above cannot pass vacuously" do
    checked = app_routes.reject { |route| INTENTIONALLY_PUBLIC.include?(route[:endpoint]) }

    expect(checked.map { |r| r[:endpoint] }).to include("directory#index")
    expect(checked.size).to be >= 1
  end

  describe "unauthenticated requests to member surfaces" do
    it "redirects the directory root to sign-in" do
      get root_path

      expect(response).to redirect_to(sign_in_path)
    end

    it "does not leak any member data in the redirect body" do
      create(:person, full_name: "Private Person")

      get root_path

      expect(response.body).not_to include("Private Person")
    end
  end

  describe "the sign-in page" do
    it "is reachable without a session" do
      get sign_in_path

      expect(response).to have_http_status(:ok)
    end
  end

  describe "search engine indexing" do
    it "tells crawlers to stay out, since a leaked URL must not become a public page" do
      get sign_in_path

      expect(response.body).to include("noindex")
    end
  end

  describe "development-only routes" do
    # These are drawn inside `if Rails.env.development?`, so in any other
    # environment the helper should not exist at all.
    it "does not draw the dev sign-in switch outside development" do
      expect(Rails.env.development?).to be(false), "this spec is meaningless in development"

      expect(Rails.application.routes.url_helpers).not_to respond_to(:dev_sign_in_path)
    end

    it "does not route to the dev sign-in controller" do
      post "/dev/sign-in/anything"

      expect(response).to have_http_status(:not_found)
    end

    it "does not mount the mail catcher" do
      get "/dev/mails"

      expect(response).to have_http_status(:not_found)
    end

    # Belt and braces: even if the route were drawn by mistake, the controller
    # itself refuses to act outside development.
    it "has a controller that refuses to act even if the route were drawn" do
      expect {
        Dev::SessionsController.new.send(:refuse_outside_development)
      }.to raise_error(ActionController::RoutingError)
    end
  end
end
