require "rails_helper"

RSpec.describe "Authentication", type: :request do
  let(:client_id) { "test-client.apps.googleusercontent.com" }

  before do
    OmniAuth.config.test_mode = true
    allow(SessionsController).to receive(:google_client_id).and_return(client_id)
    allow(SessionsController).to receive(:google_configured?).and_return(true)
  end

  after do
    OmniAuth.config.mock_auth[:google_oauth2] = nil
    OmniAuth.config.test_mode = false
  end

  def mock_google(id_info_overrides = {})
    id_info = {
      "iss" => "https://accounts.google.com",
      "aud" => client_id,
      "sub" => "108000000000000000042",
      "hd" => "code.berlin",
      "email" => "newcomer@code.berlin",
      "email_verified" => true,
      "name" => "New Comer",
      "picture" => "https://lh3.googleusercontent.com/a/photo",
      "exp" => 10.minutes.from_now.to_i
    }.merge(id_info_overrides)

    OmniAuth.config.mock_auth[:google_oauth2] = OmniAuth::AuthHash.new(
      provider: "google_oauth2",
      uid: id_info["sub"],
      info: { email: id_info["email"], name: id_info["name"] },
      extra: { id_info: id_info }
    )
    Rails.application.env_config["omniauth.auth"] = OmniAuth.config.mock_auth[:google_oauth2]
  end

  describe "signing in with Google for the first time" do
    it "does NOT create a person before consent (P0-9 AC 1)" do
      mock_google

      expect { get "/auth/google_oauth2/callback" }.not_to change(Person, :count)

      expect(response).to redirect_to(onboarding_consent_path)
    end

    it "does not write an identity either" do
      mock_google

      expect { get "/auth/google_oauth2/callback" }.not_to change(Identity, :count)
    end

    it "creates the person, identity, role and consents together once consent is given" do
      mock_google
      get "/auth/google_oauth2/callback"

      expect {
        post "/onboarding/consent", params: {
          consents: { "directory_profile" => "1", "contact_relay" => "1", "digest_email" => "0" }
        }
      }.to change(Person, :count).by(1)
        .and change(Identity, :count).by(1)

      person = Person.last
      expect(person.full_name).to eq("New Comer")
      expect(person.roles).to include("member")
      expect(person.identities.sole).to have_attributes(
        provider: "google_oauth2", email: "newcomer@code.berlin", hosted_domain: "code.berlin"
      )
      # Consent is the gate; the profile steps come after it (P0-5).
      expect(response).to redirect_to(onboarding_path)
    end

    it "records a row for every purpose, including the declines" do
      mock_google
      get "/auth/google_oauth2/callback"
      post "/onboarding/consent", params: {
        consents: { "directory_profile" => "1", "contact_relay" => "1", "digest_email" => "0" }
      }

      person = Person.last
      expect(Consent.granted?(person, "directory_profile")).to be(true)
      expect(Consent.granted?(person, "contact_relay")).to be(true)
      expect(Consent.granted?(person, "digest_email")).to be(false)
      expect(person.consents.count).to eq(3)
    end

    it "stamps each consent with the policy version in force" do
      mock_google
      get "/auth/google_oauth2/callback"
      post "/onboarding/consent", params: { consents: { "directory_profile" => "1" } }

      expect(Consent.pluck(:policy_version).uniq).to eq([ PrivacyPolicy::CURRENT_VERSION ])
    end

    it "creates nothing at all when the required purpose is declined" do
      mock_google
      get "/auth/google_oauth2/callback"

      expect {
        post "/onboarding/consent", params: {
          consents: { "directory_profile" => "0", "digest_email" => "1" }
        }
      }.not_to change(Person, :count)

      expect(flash[:alert]).to match(/cannot be created without consent/i)
    end
  end

  describe "signing in with Google as an existing member" do
    it "signs them straight in, with no second consent prompt" do
      person = create(:person, full_name: "Returning Member")
      create(:identity, :google, person: person, uid: "108000000000000000042")

      mock_google
      expect { get "/auth/google_oauth2/callback" }.not_to change(Person, :count)

      expect(response).to redirect_to(root_path)
      follow_redirect!
      expect(response.body).to include("Returning Member")
    end

    it "refuses a suspended member" do
      person = create(:person, :suspended)
      create(:identity, :google, person: person, uid: "108000000000000000042")

      mock_google
      get "/auth/google_oauth2/callback"

      expect(response).to redirect_to(sign_in_path)
      expect(flash[:alert]).to match(/not available/i)
    end
  end

  describe "rejecting non-institutional accounts (P0-1 AC 2)" do
    it "rejects a personal Gmail with a clear explanation" do
      mock_google("hd" => nil, "email" => "someone@gmail.com")

      expect { get "/auth/google_oauth2/callback" }.not_to change(Person, :count)

      expect(response).to redirect_to(sign_in_path)
      expect(flash[:alert]).to include("code.berlin")
      expect(flash[:alert]).to match(/personal email/i), "should point graduates at the alumni route"
    end

    # The spoofing case P0-1 AC 3 is written for.
    it "rejects an account whose email claims code.berlin but has no hd" do
      mock_google("hd" => nil, "email" => "impostor@code.berlin")

      expect { get "/auth/google_oauth2/callback" }.not_to change(Person, :count)
      expect(response).to redirect_to(sign_in_path)
    end

    it "rejects a different Workspace domain" do
      mock_google("hd" => "other-university.edu")

      expect { get "/auth/google_oauth2/callback" }.not_to change(Person, :count)
    end
  end

  describe "signing out" do
    it "invalidates the session server-side, not just in the browser" do
      person = create(:person)
      identity = create(:identity, :email_link, person: person, email: "x@gmail.com")
      get magic_link_path(token: Auth::MagicLink.generate_token(identity))

      expect(Session.where(person: person).where(revoked_at: nil).count).to eq(1)

      delete "/sign-out"

      expect(Session.where(person: person).where(revoked_at: nil)).to be_empty
    end

    it "stops the old cookie working afterwards" do
      person = create(:person)
      identity = create(:identity, :email_link, person: person, email: "x@gmail.com")
      get magic_link_path(token: Auth::MagicLink.generate_token(identity))
      delete "/sign-out"

      get root_path
      expect(response).to redirect_to(sign_in_path)
    end
  end

  describe "the magic-link round trip" do
    it "signs a member in and does not work a second time" do
      person = create(:person, full_name: "Alum Person")
      identity = create(:identity, :email_link, person: person, email: "alum@gmail.com")
      token = Auth::MagicLink.generate_token(identity)

      get magic_link_path(token: token)
      expect(response).to redirect_to(root_path)

      delete "/sign-out"

      get magic_link_path(token: token)
      expect(response).to redirect_to(sign_in_path)
      expect(flash[:alert]).to match(/expired or has already been used/i)
    end

    it "gives the same answer for a known and an unknown address" do
      create(:identity, :email_link, email: "known@gmail.com")

      post "/sign-in/link", params: { email: "known@gmail.com" }
      known = flash[:notice]

      post "/sign-in/link", params: { email: "nobody@gmail.com" }
      unknown = flash[:notice]

      expect(known).to eq(unknown)
    end
  end
end
