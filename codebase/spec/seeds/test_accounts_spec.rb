require "rails_helper"
require Rails.root.join("db/seeds/semesters")
require Rails.root.join("db/seeds/test_accounts")

# The point of these accounts is that someone can sign in with them. A seed that
# creates a Person without a usable Identity looks fine and unblocks nobody.
RSpec.describe Seeds::TestAccounts do
  let(:silent) { StringIO.new }

  before { Seeds::Semesters.call(io: silent) }

  it "creates one signed-in-able account per entry, and can be run twice" do
    expect { described_class.call(io: silent) }
      .to change(Person, :count).by(described_class::ACCOUNTS.size)

    expect { described_class.call(io: silent) }.not_to change(Person, :count)
    expect(Identity.where(provider: "email_link").count).to eq(described_class::ACCOUNTS.size)
  end

  it "produces identities that the magic link flow accepts" do
    described_class.call(io: silent)
    identity = Identity.find_by(provider: "email_link", uid: "member@codebase.test")

    expect(identity).to be_verified
    expect(Auth::MagicLink.redeem(Auth::MagicLink.generate_token(identity)))
      .to eq(identity.person)
  end

  it "consents each account into the directory, so it is listed and contactable" do
    described_class.call(io: silent)
    person = Identity.find_by(uid: "member@codebase.test").person

    Consent::PURPOSES.each do |purpose|
      expect(Consent.granted?(person, purpose)).to be(true), "expected #{purpose} granted"
    end
  end

  it "grants the admin account the roles that reach the moderation surfaces" do
    described_class.call(io: silent)
    admin = Identity.find_by(uid: "admin@codebase.test").person

    expect(admin.roles).to include("admin", "moderator")
  end

  # These are synthetic people wearing the same flag as the rest of the demo
  # content, so one purge removes all of it.
  it "flags the accounts as demo records" do
    described_class.call(io: silent)

    expect(Person.where(demo_record: true).count).to eq(described_class::ACCOUNTS.size)
  end

  it "only uses addresses under the reserved .test TLD" do
    expect(described_class::ACCOUNTS.map { |account| account[:email] })
      .to all(end_with(".test"))
  end

  describe ".link!" do
    it "makes a real address signed-in-able, and is idempotent" do
      person = described_class.link!(email: "someone@code.berlin", full_name: "Someone", io: silent)

      expect { described_class.link!(email: "someone@code.berlin", io: silent) }
        .not_to change(Identity, :count)

      identity = Identity.find_by(provider: "email_link", uid: "someone@code.berlin")
      expect(identity.person).to eq(person)
      expect(Auth::MagicLink.redeem(Auth::MagicLink.generate_token(identity))).to eq(person)
    end

    it "normalizes the address, so a stray capital does not create a second account" do
      described_class.link!(email: "  Someone@Code.Berlin ", io: silent)

      expect(Identity.find_by(provider: "email_link", uid: "someone@code.berlin")).to be_present
    end

    # db:demo:purge exists to remove synthetic content. Deleting the account the
    # developer signs in with would be a surprising way to find that out.
    it "does not flag the account as a demo record" do
      person = described_class.link!(email: "someone@code.berlin", io: silent)

      expect(person.demo_record).to be_falsey
    end

    it "rejects anything that is not an address" do
      expect { described_class.link!(email: "not-an-email", io: silent) }
        .to raise_error(/does not look like an email/)
    end
  end

  it "refuses to run outside development and test" do
    allow(Rails).to receive(:env).and_return(ActiveSupport::StringInquirer.new("production"))

    expect { described_class.call(io: silent) }.to raise_error(/Refusing to create test accounts/)
  end
end
