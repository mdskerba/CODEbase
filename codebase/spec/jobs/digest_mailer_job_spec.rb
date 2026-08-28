require "rails_helper"

RSpec.describe DigestMailerJob do
  def consenting_student(**attributes)
    create(:person, :contactable, status: "student", programme: "se", **attributes).tap do |person|
      Consent.record!(person: person, purpose: "digest_email", granted: true)
    end
  end

  it "sends to a member with enough to say" do
    consenting_student
    create_list(:person, 3, programme: "se")

    expect { described_class.perform_now }.to change { ActionMailer::Base.deliveries.count }.by(1)
  end

  # AC 3, and the reason the job still stamps last_digest_sent_at below.
  it "sends nothing when there are fewer than three items" do
    consenting_student
    create(:person, programme: "se")

    expect { described_class.perform_now }.not_to change { ActionMailer::Base.deliveries.count }
  end

  it "still marks a suppressed digest as sent, so quiet weeks do not pile up" do
    person = consenting_student

    described_class.perform_now

    expect(person.reload.last_digest_sent_at).to be_present
  end

  it "skips a member who never consented" do
    create(:person, :contactable, status: "student", programme: "se")
    create_list(:person, 3, programme: "se")

    expect { described_class.perform_now }.not_to change { ActionMailer::Base.deliveries.count }
  end

  it "skips a member who chose never" do
    consenting_student(digest_frequency: "never")
    create_list(:person, 3, programme: "se")

    expect { described_class.perform_now }.not_to change { ActionMailer::Base.deliveries.count }
  end

  it "does not send twice in one week to a student" do
    consenting_student(last_digest_sent_at: 2.days.ago)
    create_list(:person, 3, programme: "se")

    expect { described_class.perform_now }.not_to change { ActionMailer::Base.deliveries.count }
  end

  describe "the email itself" do
    it "renders, and carries a login-free unsubscribe link (AC 4)" do
      person = consenting_student
      create_list(:person, 3, programme: "se")

      described_class.perform_now

      mail = ActionMailer::Base.deliveries.last
      expect(mail.to).to eq([ person.contact_email ])
      expect(mail.body.to_s).to include("/digest/unsubscribe/")
      expect(mail["List-Unsubscribe"]).to be_present
    end

    it "says what is actually inside, rather than 'your weekly digest'" do
      consenting_student
      create_list(:person, 3, programme: "se")

      described_class.perform_now

      expect(ActionMailer::Base.deliveries.last.subject).to match(/3 new members/)
    end
  end
end
