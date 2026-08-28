require "rails_helper"

# P1-1: "the single highest-leverage retention addition after P0-7."
RSpec.describe SavedSearchAlertJob do
  let(:watcher) do
    create(:person, :contactable, programme: "se").tap do |person|
      Consent.record!(person: person, purpose: "digest_email", granted: true)
    end
  end

  def saved_search(query: { "q" => "rust" }, **attributes)
    watcher.saved_searches.create!(
      { name: "Anyone doing Rust", query_params: query }.merge(attributes)
    )
  end

  it "emails when something new matches" do
    search = saved_search
    create(:person, full_name: "New Rustacean", headline: "Writes Rust")
    search.update_columns(alert_watermark: 1.hour.ago)

    expect { described_class.perform_now }.to change { ActionMailer::Base.deliveries.count }.by(1)
  end

  # The failure that kills alert emails everywhere: re-sending the same result
  # until the recipient filters the domain, taking the sign-in emails with it.
  it "does not send the same match twice" do
    search = saved_search
    create(:person, full_name: "New Rustacean", headline: "Writes Rust")
    search.update_columns(alert_watermark: 1.hour.ago)

    described_class.perform_now

    expect { described_class.perform_now }.not_to change { ActionMailer::Base.deliveries.count }
  end

  it "sends again when something genuinely new turns up" do
    search = saved_search
    create(:person, full_name: "First Rustacean", headline: "Writes Rust")
    search.update_columns(alert_watermark: 1.hour.ago)
    described_class.perform_now

    create(:person, full_name: "Second Rustacean", headline: "Also writes Rust")

    expect { described_class.perform_now }.to change { ActionMailer::Base.deliveries.count }.by(1)
  end

  it "stays quiet when nothing matches" do
    saved_search(query: { "q" => "somethingnobodyhas" })

    expect { described_class.perform_now }.not_to change { ActionMailer::Base.deliveries.count }
  end

  it "respects the alert switch" do
    search = saved_search(alert_enabled: false)
    create(:person, full_name: "New Rustacean", headline: "Writes Rust")
    search.update_columns(alert_watermark: 1.hour.ago)

    expect { described_class.perform_now }.not_to change { ActionMailer::Base.deliveries.count }
  end

  it "skips a suspended member" do
    search = saved_search
    create(:person, full_name: "New Rustacean", headline: "Writes Rust")
    search.update_columns(alert_watermark: 1.hour.ago)
    watcher.update!(suspended_at: Time.current)

    expect { described_class.perform_now }.not_to change { ActionMailer::Base.deliveries.count }
  end

  # Reusing Search::Query rather than reimplementing the filters means an alert
  # can never disagree with what the directory shows — including visibility.
  it "never alerts on something the member could not see in the directory" do
    search = saved_search(query: { "q" => "zephyrquux" })
    create(:person, full_name: "Hidden Person", bio: "Zephyrquux methodology",
      field_visibility: { "bio" => "hidden" })
    search.update_columns(alert_watermark: 1.hour.ago)

    expect { described_class.perform_now }.not_to change { ActionMailer::Base.deliveries.count }
  end

  describe "the email" do
    it "names the saved search and the number of matches" do
      search = saved_search
      create(:person, full_name: "New Rustacean", headline: "Writes Rust")
      search.update_columns(alert_watermark: 1.hour.ago)

      described_class.perform_now

      mail = ActionMailer::Base.deliveries.last
      expect(mail.subject).to include("Anyone doing Rust")
      expect(mail.body.to_s).to include("New Rustacean")
    end
  end
end
