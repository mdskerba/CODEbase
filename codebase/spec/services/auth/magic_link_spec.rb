require "rails_helper"

# The credential that outlives graduation. Whatever OQ-1's answer turns out to
# be, this ships in v1: retrofitting it later strands exactly the alumni cohort
# the directory most needs (PRD §2.2).
RSpec.describe Auth::MagicLink do
  let(:person) { create(:person) }
  let!(:identity) { create(:identity, :email_link, person: person, email: "alum@gmail.com") }

  describe ".request" do
    it "emails a link to a known address" do
      expect { described_class.request(email: "alum@gmail.com") }
        .to have_enqueued_mail(AuthMailer, :magic_link)
    end

    # Not leaking membership is the point: this directory's membership list is
    # itself personal data, and an open "does this address have an account?"
    # oracle would publish it to anyone who asks.
    it "reports success for an unknown address without sending anything" do
      expect { described_class.request(email: "stranger@example.com") }
        .not_to have_enqueued_mail(AuthMailer, :magic_link)

      expect(described_class.request(email: "stranger@example.com")).to be(true)
    end

    it "reports the same result for known and unknown addresses" do
      known = described_class.request(email: "alum@gmail.com")
      unknown = described_class.request(email: "stranger@example.com")

      expect(known).to eq(unknown)
    end

    it "is case- and space-insensitive about the address" do
      expect { described_class.request(email: "  Alum@Gmail.com ") }
        .to have_enqueued_mail(AuthMailer, :magic_link)
    end

    it "refuses to send to a suspended member" do
      person.update!(suspended_at: Time.current)

      expect { described_class.request(email: "alum@gmail.com") }
        .not_to have_enqueued_mail(AuthMailer, :magic_link)
    end

    it "actually renders and delivers, rather than only enqueuing something broken" do
      perform_enqueued_jobs do
        described_class.request(email: "alum@gmail.com")
      end

      mail = ActionMailer::Base.deliveries.last
      expect(mail.to).to eq([ "alum@gmail.com" ])
      expect(mail.body.to_s).to include("/sign-in/link/")
    end
  end

  describe ".redeem" do
    it "returns the person for a fresh token" do
      token = described_class.generate_token(identity)

      expect(described_class.redeem(token)).to eq(person)
    end

    it "rejects a token after 15 minutes" do
      token = described_class.generate_token(identity)

      travel 16.minutes do
        expect(described_class.redeem(token)).to be_nil
      end
    end

    it "still accepts it at 14 minutes" do
      token = described_class.generate_token(identity)

      travel 14.minutes do
        expect(described_class.redeem(token)).to eq(person)
      end
    end

    it "is single use — a link in a forwarded or archived email is spent" do
      token = described_class.generate_token(identity)

      expect(described_class.redeem(token)).to eq(person)
      expect(described_class.redeem(token)).to be_nil
    end

    it "is invalidated when the address it was sent to changes" do
      token = described_class.generate_token(identity)
      identity.update!(email: "different@gmail.com")

      expect(described_class.redeem(token)).to be_nil
    end

    it "rejects nonsense without raising" do
      [ nil, "", "not.a.token", "a.b.c" ].each do |bad|
        expect { described_class.redeem(bad) }.not_to raise_error
        expect(described_class.redeem(bad)).to be_nil
      end
    end

    it "marks the address verified, which is what makes the account durable" do
      unverified = create(:identity, :email_link, email: "new@gmail.com", email_verified_at: nil)
      token = described_class.generate_token(unverified)

      described_class.redeem(token)

      expect(unverified.reload.email_verified_at).to be_present
    end

    it "refuses a suspended member even with a valid token" do
      token = described_class.generate_token(identity)
      person.update!(suspended_at: Time.current)

      expect(described_class.redeem(token)).to be_nil
    end
  end

  describe "the alumni path end to end (P0-1 AC 5)" do
    it "keeps a member signed in after their Workspace identity is gone" do
      workspace = create(:identity, :google, person: person)

      # Graduation: IT deactivates the Workspace account and the Google
      # credential stops working.
      workspace.destroy!

      token = described_class.generate_token(identity.reload)

      expect(described_class.redeem(token)).to eq(person)
      expect(person.reload.identities.count).to eq(1)
    end
  end
end
