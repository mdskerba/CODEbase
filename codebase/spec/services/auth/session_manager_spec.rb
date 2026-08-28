require "rails_helper"

# P0-1 AC 6: "Sessions expire after 30 days of inactivity; logout invalidates
# server-side." Server-side is the operative word — a cookie the client simply
# stops sending is not a revoked session.
RSpec.describe Auth::SessionManager do
  let(:person) { create(:person) }

  describe ".start" do
    it "returns a token that is not what gets stored" do
      token, session = described_class.start(person: person, ip: "127.0.0.1", user_agent: "rspec")

      expect(token).to be_present
      expect(session.token_digest).not_to eq(token)

      stored = Session.connection.select_value(
        Session.sanitize_sql([ "SELECT token_digest FROM sessions WHERE id = ?", session.id ])
      )
      expect(stored).not_to include(token)
    end

    it "records where the session came from, for the audit trail" do
      _token, session = described_class.start(person: person, ip: "10.0.0.9", user_agent: "Firefox")

      expect(session).to have_attributes(ip: "10.0.0.9", user_agent: "Firefox")
    end

    it "expires 30 days out" do
      _token, session = described_class.start(person: person)

      expect(session.expires_at).to be_within(1.minute).of(30.days.from_now)
    end
  end

  describe ".resolve" do
    it "finds the person behind a valid token" do
      token, = described_class.start(person: person)

      expect(described_class.resolve(token)).to eq(person)
    end

    it "returns nil for a token that was never issued" do
      expect(described_class.resolve("made-up-token")).to be_nil
    end

    it "returns nil for a blank token rather than matching a blank digest" do
      expect(described_class.resolve(nil)).to be_nil
      expect(described_class.resolve("")).to be_nil
    end

    it "slides the expiry forward on use, so active members are not logged out" do
      token, session = described_class.start(person: person)
      session.update!(last_active_at: 20.days.ago, expires_at: 10.days.from_now)

      described_class.resolve(token)

      expect(session.reload.expires_at).to be_within(1.minute).of(30.days.from_now)
    end

    it "refuses a session that has passed its expiry" do
      token, session = described_class.start(person: person)
      session.update!(expires_at: 1.minute.ago)

      expect(described_class.resolve(token)).to be_nil
    end

    it "refuses a session after 30 days of genuine inactivity" do
      token, session = described_class.start(person: person)
      session.update!(last_active_at: 31.days.ago, expires_at: 1.day.ago)

      expect(described_class.resolve(token)).to be_nil
    end
  end

  describe ".revoke" do
    it "invalidates the session server-side, not merely in the browser" do
      token, session = described_class.start(person: person)

      described_class.revoke(token)

      expect(session.reload.revoked_at).to be_present
      expect(described_class.resolve(token)).to be_nil
    end

    it "leaves the person's other sessions alone" do
      token_a, = described_class.start(person: person)
      token_b, = described_class.start(person: person)

      described_class.revoke(token_a)

      expect(described_class.resolve(token_b)).to eq(person)
    end
  end

  describe ".revoke_all_for" do
    it "signs the person out everywhere, which erasure and suspension both need" do
      token_a, = described_class.start(person: person)
      token_b, = described_class.start(person: person)

      described_class.revoke_all_for(person)

      expect(described_class.resolve(token_a)).to be_nil
      expect(described_class.resolve(token_b)).to be_nil
    end
  end

  describe "suspended members" do
    it "cannot resolve a session once suspended (P0-10)" do
      token, = described_class.start(person: person)
      person.update!(suspended_at: Time.current)

      expect(described_class.resolve(token)).to be_nil
    end
  end
end
