require "rails_helper"

RSpec.describe "Privacy (P0-9)", type: :request do
  let(:person) do
    create(:person, :contactable, full_name: "Private Person", headline: "Findable headline")
  end

  before do
    Privacy::ConsentRecorder.call(person: person,
      purposes: { "directory_profile" => true, "contact_relay" => true, "digest_email" => true })
    sign_in_as(person)
  end

  # AC 2: "withdrawing directory consent removes the profile from search within
  # 60 seconds." It is immediate here — the denormalised flag flips in the same
  # request.
  describe "withdrawing directory consent" do
    it "removes the profile from search straight away" do
      viewer = create(:person)
      expect(Search::Query.call(viewer: viewer, filters: { q: "Findable" }).people).to include(person)

      patch settings_privacy_path, params: { consents: { "directory_profile" => "0" } }

      expect(Search::Query.call(viewer: viewer, filters: { q: "Findable" }).people).not_to include(person)
    end

    it "takes well under 60 seconds" do
      elapsed = time_taken do
        patch settings_privacy_path, params: { consents: { "directory_profile" => "0" } }
      end

      expect(elapsed).to be < 5
      expect(person.reload.directory_listed).to be(false)
    end

    it "records the withdrawal rather than editing the original grant" do
      expect {
        patch settings_privacy_path, params: { consents: { "directory_profile" => "0" } }
      }.to change { Consent.where(person: person, purpose: "directory_profile").count }.by(1)

      expect(Consent.granted?(person, "directory_profile")).to be(false)
    end

    it "does not delete the profile — withdrawal is not erasure" do
      patch settings_privacy_path, params: { consents: { "directory_profile" => "0" } }

      expect(Person.find_by(id: person.id)).to be_present
    end
  end

  describe "withdrawing one purpose at a time (AC 2: per-purpose)" do
    it "turns off the relay without touching the directory listing" do
      patch settings_privacy_path, params: {
        consents: { "directory_profile" => "1", "contact_relay" => "0", "digest_email" => "1" }
      }

      person.reload
      expect(person.directory_listed).to be(true)
      expect(person.accepts_contact?).to be(false)
      expect(person.wants_digest?).to be(true)
    end

    it "turns off the digest without touching the relay" do
      patch settings_privacy_path, params: {
        consents: { "directory_profile" => "1", "contact_relay" => "1", "digest_email" => "0" }
      }

      person.reload
      expect(person.wants_digest?).to be(false)
      expect(person.accepts_contact?).to be(true)
    end
  end

  # AC 3: complete within 30 seconds, self-service.
  describe "exporting (Art. 15)" do
    it "returns a machine-readable file with no administrator involved" do
      get settings_data_export_path

      expect(response).to have_http_status(:ok)
      expect(response.media_type).to eq("application/json")
      expect(response.headers["Content-Disposition"]).to include("attachment")
    end

    it "is well inside the 30-second budget" do
      elapsed = time_taken { get settings_data_export_path }

      expect(elapsed).to be < 30
    end

    it "includes the fields hidden from other members, because this copy is theirs" do
      person.update!(bio: "Hiddenbio text", field_visibility: { "bio" => "hidden" })

      get settings_data_export_path
      payload = JSON.parse(response.body)

      expect(payload.dig("profile", "bio")).to eq("Hiddenbio text")
      expect(payload.dig("profile", "contact_email")).to eq(person.contact_email)
    end

    it "includes consent history with timestamps and policy versions" do
      get settings_data_export_path
      payload = JSON.parse(response.body)

      expect(payload["consents"]).to be_present
      expect(payload["consents"].first).to include("purpose", "granted", "recorded_at", "policy_version")
    end

    it "does not hand out live session credentials" do
      get settings_data_export_path

      expect(response.body).not_to include("token_digest")
    end

    it "offers a human-readable version too" do
      get settings_data_export_readable_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Private Person")
    end
  end

  # AC 4: irreversible, confirmed by email.
  describe "erasure (Art. 17)" do
    it "does not delete anything until the emailed link is used" do
      expect { post settings_request_deletion_path }.not_to change(Person, :count)

      expect(DeletionRequest.pending.count).to eq(1)
    end

    it "sends a confirmation email" do
      expect { post settings_request_deletion_path }
        .to have_enqueued_mail(PrivacyMailer, :confirm_deletion)
    end

    it "deletes on confirmation" do
      post settings_request_deletion_path
      token = DeletionRequest.last.confirmation_token

      expect { delete confirm_account_deletion_path(token: token) }.to change(Person, :count).by(-1)
    end

    it "writes an audit entry that survives the person" do
      post settings_request_deletion_path
      delete confirm_account_deletion_path(token: DeletionRequest.last.confirmation_token)

      event = AdminAuditEvent.where(action: AdminAuditEvent::ERASE_ACCOUNT).last
      expect(event.actor_name).to eq("Private Person")
    end

    it "confirms by email afterwards, to an address we no longer hold" do
      post settings_request_deletion_path

      expect {
        delete confirm_account_deletion_path(token: DeletionRequest.last.confirmation_token)
      }.to have_enqueued_mail(PrivacyMailer, :deletion_complete)
    end

    it "signs them out" do
      post settings_request_deletion_path
      delete confirm_account_deletion_path(token: DeletionRequest.last.confirmation_token)

      get root_path
      expect(response).to redirect_to(sign_in_path)
    end

    # A DELIBERATE DIVERGENCE from the project-membership rule immediately
    # around it, and one both privacy notices state, because a reader would
    # otherwise reasonably assume the two behave the same way.
    #
    # A project is joint work and other members have their own interest in the
    # record of it, so a membership is anonymised. A rating is one person's
    # expression about a third party, nobody else has a competing claim on it,
    # and an "anonymised" rating whose body describes the writer's own thesis
    # project names its author to anyone who was there.
    describe "investor ratings" do
      let!(:investor) { create(:investor) }
      let!(:rating) { create(:investor_rating, investor: investor, author: person) }

      it "deletes them rather than anonymising them" do
        post settings_request_deletion_path
        delete confirm_account_deletion_path(token: DeletionRequest.last.confirmation_token)

        expect(InvestorRating.exists?(rating.id)).to be(false)
      end

      it "keeps an investor entry the person suggested, but severs the pointer back to them" do
        suggested = create(:investor, :proposed, proposed_by: person)

        post settings_request_deletion_path
        delete confirm_account_deletion_path(token: DeletionRequest.last.confirmation_token)

        expect(suggested.reload).to have_attributes(proposed_by_id: nil)
      end

      it "leaves other members' ratings of the same investor untouched" do
        theirs = create(:investor_rating, investor: investor, author: create(:person, :rates_investors))

        post settings_request_deletion_path
        delete confirm_account_deletion_path(token: DeletionRequest.last.confirmation_token)

        expect(theirs.reload).to be_present
      end

      it "includes them in the export, since they are the member's own words" do
        get settings_data_export_path

        expect(response.parsed_body["investor_ratings"].first)
          .to include("investor" => investor.name, "interaction" => "pitched")
      end
    end

    it "refuses a token belonging to someone else" do
      other = create(:person)
      foreign = other.deletion_requests.create!

      delete confirm_account_deletion_path(token: foreign.confirmation_token)

      expect(Person.find_by(id: other.id)).to be_present
    end

    it "refuses an expired token" do
      post settings_request_deletion_path
      request_record = DeletionRequest.last
      request_record.update_columns(requested_at: 8.days.ago)

      expect { delete confirm_account_deletion_path(token: request_record.confirmation_token) }
        .not_to change(Person, :count)
    end
  end

  # Avoids requiring benchmark, which stops being a default gem in Ruby 4.0.
  def time_taken
    started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    yield
    Process.clock_gettime(Process::CLOCK_MONOTONIC) - started
  end
end
