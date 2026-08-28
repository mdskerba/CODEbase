require "rails_helper"

RSpec.describe Metrics::Leading do
  def metric(key, **options)
    described_class.new(**options).call.find { |m| m.key == key }
  end

  describe "the contact-relay funnel, which the PRD calls the key step" do
    it "is the ratio of sends to search sessions" do
      4.times { Event.record(Event::SEARCH_SESSION_STARTED) }
      Event.record(Event::CONTACT_REQUEST_SENT)

      expect(metric(:contact_relay_rate).value).to eq(25.0)
    end

    it "reports no data rather than dividing by zero" do
      expect(metric(:contact_relay_rate).value).to be_nil
    end
  end

  describe "zero-result rate" do
    it "measures corpus adequacy as a share of searches" do
      5.times { Event.record(Event::SEARCH_SESSION_STARTED) }
      Event.record(Event::SEARCH_ZERO_RESULTS)

      expect(metric(:zero_result_rate).value).to eq(20.0)
    end
  end

  describe "profile creation" do
    it "counts profiles when no denominator is available (OQ-3 unresolved)" do
      create_list(:person, 3)

      result = metric(:profile_creation)
      expect(result.value).to eq(3)
      expect(result.note).to match(/OQ-3/)
    end

    it "reports a rate when the eligible population is supplied" do
      create_list(:person, 4)

      expect(metric(:profile_creation, eligible_students: 10).value).to eq(40.0)
    end
  end

  describe "profile completeness" do
    it "reports the share of profiles at or above 60%" do
      create(:person, headline: "x", can_help_with: [ "y" ], programme: "se",
        cohort: create(:semester), bio: "z").tap do |person|
        person.taggings.create!(tag: Tag.normalize_and_find_or_create("React", kind: "tech"))
      end
      create(:person)

      expect(metric(:profile_completeness).value).to eq(50.0)
    end
  end

  describe "the window" do
    it "ignores events outside it" do
      Event.record(Event::SEARCH_SESSION_STARTED)
      Event.last.update!(occurred_at: 100.days.ago)

      expect(metric(:contact_relay_rate, window: 30.days).value).to be_nil
    end
  end
end
