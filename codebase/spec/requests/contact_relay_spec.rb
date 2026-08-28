require "rails_helper"

RSpec.describe "Contact relay", type: :request do
  let(:sender) { create(:person, full_name: "Sender Person", contact_email: "sender@code.berlin") }
  let(:recipient) do
    create(:person, full_name: "Recipient Person", contact_email: "recipient@code.berlin").tap do |person|
      Consent.record!(person: person, purpose: "contact_relay", granted: true)
    end
  end

  before { sign_in_as(sender) }

  describe "sending an introduction" do
    it "delivers to the recipient's contact address" do
      perform_enqueued_jobs do
        post "/people/#{recipient.id}/contact", params: { body: "Could we talk about theses?" }
      end

      mail = ActionMailer::Base.deliveries.last
      expect(mail.to).to eq([ "recipient@code.berlin" ])
      expect(mail.body.to_s).to include("Could we talk about theses?")
    end

    it "includes a link to the sender's profile automatically (AC 1)" do
      perform_enqueued_jobs do
        post "/people/#{recipient.id}/contact", params: { body: "Hello" }
      end

      expect(ActionMailer::Base.deliveries.last.body.to_s).to include("/people/#{sender.id}")
    end

    it "carries a one-click unsubscribe link that needs no login (AC 5)" do
      perform_enqueued_jobs do
        post "/people/#{recipient.id}/contact", params: { body: "Hello" }
      end

      mail = ActionMailer::Base.deliveries.last
      expect(mail.body.to_s).to include("/relay/unsubscribe/")
      expect(mail["List-Unsubscribe"]).to be_present
    end

    it "caps the body at 500 characters (AC 1)" do
      expect {
        post "/people/#{recipient.id}/contact", params: { body: "x" * 501 }
      }.not_to change(ContactRequest, :count)
    end
  end

  # AC 2. The single most important thing in this milestone.
  describe "the recipient's address" do
    it "never appears in the response to the sender" do
      post "/people/#{recipient.id}/contact", params: { body: "Hello" }
      follow_redirect!

      expect(response.body).not_to include("recipient@code.berlin")
    end

    it "never appears on the recipient's profile page" do
      get "/people/#{recipient.id}"

      expect(response.body).not_to include("recipient@code.berlin")
    end

    it "never appears in the directory listing" do
      get "/"

      expect(response.body).not_to include("recipient@code.berlin")
    end
  end

  # AC 6: "Sender sees 'sent' and nothing more — no delivery, open, or read status."
  describe "what the sender learns" do
    it "is only that it was sent" do
      post "/people/#{recipient.id}/contact", params: { body: "Hello" }

      expect(flash[:notice]).to eq("Sent.")
    end

    it "does not distinguish a blocked recipient from one who has opted out" do
      ContactBlock.create!(blocker: recipient, blocked: sender)
      post "/people/#{recipient.id}/contact", params: { body: "Hello" }
      blocked_message = flash[:alert]

      other = create(:person, contact_email: "other@code.berlin", inbound_contact_enabled: false)
      post "/people/#{other.id}/contact", params: { body: "Hello" }

      expect(flash[:alert]).to eq(blocked_message)
    end
  end

  describe "rate limits (AC 3)" do
    it "allows five in a day" do
      5.times do |i|
        target = create(:person, contact_email: "t#{i}@code.berlin")
        Consent.record!(person: target, purpose: "contact_relay", granted: true)
        post "/people/#{target.id}/contact", params: { body: "Hello" }
      end

      expect(ContactRequest.sent_by(sender).count).to eq(5)
    end

    it "refuses the sixth in a day" do
      6.times do |i|
        target = create(:person, contact_email: "t#{i}@code.berlin")
        Consent.record!(person: target, purpose: "contact_relay", granted: true)
        post "/people/#{target.id}/contact", params: { body: "Hello" }
      end

      expect(ContactRequest.sent_by(sender).count).to eq(5)
      expect(flash[:alert]).to match(/5 introductions per day/)
    end

    it "refuses the sixteenth in a week" do
      15.times do |i|
        ContactRequest.create!(sender: sender, recipient: create(:person, :contactable),
          body: "seeded", sent_at: (i % 5 + 1).days.ago)
      end

      post "/people/#{recipient.id}/contact", params: { body: "Hello" }

      expect(flash[:alert]).to match(/15 introductions per week/)
    end

    it "counts rows rather than a cache, so a restart does not reset the allowance" do
      5.times { ContactRequest.create!(sender: sender, recipient: create(:person, :contactable), body: "x") }

      expect(ContactRequest.remaining_today(sender)).to eq(0)
    end
  end

  describe "opting out (AC 4)" do
    it "lets the recipient block a sender" do
      sign_in_as(recipient)
      post "/people/#{sender.id}/block"

      expect(ContactBlock.exists?(blocker: recipient, blocked: sender)).to be(true)
    end

    it "stops a blocked sender getting through" do
      ContactBlock.create!(blocker: recipient, blocked: sender)

      expect {
        post "/people/#{recipient.id}/contact", params: { body: "Hello" }
      }.not_to change(ContactRequest, :count)
    end

    it "lets a member disable inbound requests entirely" do
      recipient.update!(inbound_contact_enabled: false)

      expect {
        post "/people/#{recipient.id}/contact", params: { body: "Hello" }
      }.not_to change(ContactRequest, :count)
    end

    it "refuses a recipient who never consented to the relay" do
      no_consent = create(:person, contact_email: "quiet@code.berlin")

      expect {
        post "/people/#{no_consent.id}/contact", params: { body: "Hello" }
      }.not_to change(ContactRequest, :count)
    end
  end

  describe "the unsubscribe link" do
    let(:token) { recipient.relay_unsubscribe_token! }

    it "is reachable without signing in" do
      reset_session_cookies

      get "/relay/unsubscribe/#{token}"

      expect(response).to have_http_status(:ok)
    end

    # Mail clients and scanners prefetch links; an unsubscribe that fired on GET
    # would opt people out of things they never clicked.
    it "does not take effect merely by being fetched" do
      get "/relay/unsubscribe/#{token}"

      expect(recipient.reload.relay_unsubscribed_at).to be_nil
    end

    it "takes effect immediately on confirmation" do
      post "/relay/unsubscribe/#{token}"

      expect(recipient.reload.relay_unsubscribed_at).to be_present
      expect(recipient.reload.inbound_contact_enabled).to be(false)
    end

    it "records the withdrawal as a consent event, not just a flag" do
      expect { post "/relay/unsubscribe/#{token}" }
        .to change { Consent.granted?(recipient.reload, "contact_relay") }.from(true).to(false)
    end

    it "stops further introductions reaching them" do
      post "/relay/unsubscribe/#{token}"

      expect {
        post "/people/#{recipient.id}/contact", params: { body: "Hello" }
      }.not_to change(ContactRequest, :count)
    end

    it "returns gone for an unrecognised token, without revealing anything" do
      get "/relay/unsubscribe/not-a-real-token"

      expect(response).to have_http_status(:gone)
    end
  end

  def reset_session_cookies
    cookies.delete(ApplicationController::SESSION_COOKIE)
  end
end
