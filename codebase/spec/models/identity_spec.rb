require "rails_helper"

# The load-bearing decision of P0-1: the account identity is NOT the Google
# account. A Person owns many Identities, so the account survives Workspace
# deactivation at graduation (OQ-1, whatever its answer turns out to be).
RSpec.describe Identity do
  describe "validations" do
    it { is_expected.to validate_presence_of(:uid) }

    it "refuses the same provider identity twice" do
      create(:identity, provider: "google_oauth2", uid: "abc")

      expect { create(:identity, provider: "google_oauth2", uid: "abc") }
        .to raise_error(ActiveRecord::RecordInvalid)
    end

    it "lets the same uid exist under different providers" do
      create(:identity, provider: "google_oauth2", uid: "shared@example.com")

      expect { create(:identity, provider: "email_link", uid: "shared@example.com") }
        .not_to raise_error
    end

    it "rejects a provider outside the supported set" do
      identity = build(:identity, provider: "facebook")

      expect(identity).not_to be_valid
    end

    it "requires a well-formed email" do
      expect(build(:identity, email: "not-an-email")).not_to be_valid
    end
  end

  describe "email storage" do
    it "encrypts the email at rest" do
      identity = create(:identity, email: "person@code.berlin")

      raw = Identity.connection.select_value(
        Identity.sanitize_sql([ "SELECT email FROM identities WHERE id = ?", identity.id ])
      )

      expect(raw).not_to include("person@code.berlin")
      expect(identity.reload.email).to eq("person@code.berlin")
    end

    it "stays queryable, which is what magic-link sign-in needs" do
      create(:identity, email: "findable@code.berlin")

      expect(Identity.find_by(email: "findable@code.berlin")).to be_present
    end

    it "normalises case and space, so Person@code.berlin is not a second account" do
      identity = create(:identity, email: "  Person@Code.Berlin  ")

      expect(identity.email).to eq("person@code.berlin")
      expect(Identity.find_by(email: "person@code.berlin")).to eq(identity)
    end
  end

  describe "#workspace?" do
    it "is true for a verified code.berlin Google identity" do
      expect(build(:identity, :google, hosted_domain: "code.berlin")).to be_workspace
    end

    it "is false for a linked personal credential" do
      expect(build(:identity, :email_link)).not_to be_workspace
    end
  end

  describe "a person's credentials" do
    it "allows a person to hold both a Workspace and a personal credential" do
      person = create(:person)
      create(:identity, :google, person: person)
      create(:identity, :email_link, person: person)

      expect(person.reload.identities.count).to eq(2)
    end

    it "knows whether the account would survive losing Workspace access (G2)" do
      person = create(:person)
      create(:identity, :google, person: person)

      expect(person.reload).not_to be_durable_without_workspace

      create(:identity, :email_link, person: person, email_verified_at: Time.current)

      expect(person.reload).to be_durable_without_workspace
    end

    it "does not count an unverified personal email as a durable credential" do
      person = create(:person)
      create(:identity, :google, person: person)
      create(:identity, :email_link, person: person, email_verified_at: nil)

      expect(person.reload).not_to be_durable_without_workspace
    end
  end
end
