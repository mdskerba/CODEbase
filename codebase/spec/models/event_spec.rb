require "rails_helper"

RSpec.describe Event do
  describe ".record" do
    it "stores a named event with properties" do
      person = create(:person)

      event = described_class.record(described_class::SEARCH_SESSION_STARTED,
        person: person, facet_count: 2)

      expect(event).to have_attributes(name: "search_session_started", person: person)
      expect(event.properties).to eq({ "facet_count" => 2 })
    end

    it "rejects an event name with no metric behind it" do
      expect(described_class.record("random_curiosity")).to be_nil
    end

    # Instrumentation that can break a request is worse than instrumentation
    # that occasionally misses a row.
    it "never raises, whatever goes wrong" do
      allow(described_class).to receive(:create!).and_raise(ActiveRecord::StatementInvalid, "boom")

      expect { described_class.record(described_class::PROFILE_CREATED) }.not_to raise_error
    end
  end

  # M5b: "instrumentation must not become a back door around Art. 17."
  describe "when the person is erased" do
    it "keeps the event but detaches it from the person" do
      person = create(:person)
      described_class.record(described_class::SEARCH_SESSION_STARTED, person: person)

      expect { Privacy::Eraser.new(person).call }.not_to change(described_class, :count)

      expect(described_class.last.person_id).to be_nil
    end

    it "leaves nothing identifying behind in the properties" do
      person = create(:person, full_name: "Erasable Person")
      described_class.record(described_class::PROFILE_CREATED, person: person, provider: "google_oauth2")

      Privacy::Eraser.new(person).call

      payload = described_class.last.attributes.to_json
      expect(payload).not_to include("Erasable Person")
      expect(payload).not_to include(person.id)
    end
  end
end
