require "rails_helper"

RSpec.describe Retention::Digest do
  let(:student) do
    create(:person, :contactable, status: "student", programme: "se").tap do |person|
      Consent.record!(person: person, purpose: "digest_email", granted: true)
    end
  end

  describe "cadence" do
    it "is weekly for students and monthly for alumni (P0-8)" do
      alumnus = create(:person, status: "alumnus")

      expect(described_class.frequency_for(student)).to eq("weekly")
      expect(described_class.frequency_for(alumnus)).to eq("monthly")
    end

    it "respects an explicit choice over the default" do
      student.update!(digest_frequency: "monthly")

      expect(described_class.frequency_for(student)).to eq("monthly")
    end
  end

  # AC 1: opt-in, unchecked by default, separately consented.
  describe "who is due" do
    it "excludes anyone who has not consented" do
      no_consent = create(:person, :contactable, status: "student")

      expect(described_class.due?(no_consent)).to be(false)
    end

    it "includes a consenting student who has never been sent one" do
      expect(described_class.due?(student)).to be(true)
    end

    it "excludes someone who chose never (AC 2)" do
      student.update!(digest_frequency: "never")

      expect(described_class.due?(student)).to be(false)
    end

    it "excludes a student sent one three days ago" do
      student.update!(last_digest_sent_at: 3.days.ago)

      expect(described_class.due?(student)).to be(false)
    end

    it "includes a student sent one eight days ago" do
      student.update!(last_digest_sent_at: 8.days.ago)

      expect(described_class.due?(student)).to be(true)
    end

    it "waits a month for an alumnus" do
      alumnus = create(:person, :contactable, status: "alumnus", last_digest_sent_at: 8.days.ago)
      Consent.record!(person: alumnus, purpose: "digest_email", granted: true)

      expect(described_class.due?(alumnus)).to be(false)
    end

    it "excludes a suspended member" do
      student.update!(suspended_at: Time.current)

      expect(described_class.due?(student)).to be(false)
    end
  end

  describe "contents" do
    it "surfaces new members in the same programme" do
      same = create(:person, programme: "se", full_name: "Same Programme")
      other = create(:person, programme: "ddi", full_name: "Other Programme")

      payload = described_class.new(student, since: 1.day.ago).payload

      expect(payload.new_members).to include(same)
      expect(payload.new_members).not_to include(other)
    end

    it "never includes the recipient themselves" do
      payload = described_class.new(student, since: 1.day.ago).payload

      expect(payload.new_members).not_to include(student)
    end

    it "prefers projects matching the member's own tags" do
      tag = Tag.normalize_and_find_or_create("Rust", kind: "tech")
      student.taggings.create!(tag: tag)

      matching = create(:project, title: "Rust thing")
      matching.taggings.create!(tag: tag)
      create(:project, title: "Unrelated thing")

      payload = described_class.new(student, since: 1.day.ago).payload

      expect(payload.new_projects.map(&:title)).to eq([ "Rust thing" ])
    end

    it "excludes private projects" do
      create(:project, :private_project, title: "Secret")

      payload = described_class.new(student, since: 1.day.ago).payload

      expect(payload.new_projects.map(&:title)).not_to include("Secret")
    end

    it "hides alumni-only projects from a current student" do
      create(:project, :alumni_only, title: "Alumni only thing")

      payload = described_class.new(student, since: 1.day.ago).payload

      expect(payload.new_projects.map(&:title)).not_to include("Alumni only thing")
    end
  end

  # AC 3. A thin digest is worse than none: it teaches people that mail from
  # this domain is not worth opening, and that habit costs the magic links too.
  describe "the three-item floor" do
    it "is not worth sending with two items" do
      create_list(:person, 2, programme: "se")

      expect(described_class.new(student, since: 1.day.ago).payload).not_to be_worth_sending
    end

    it "is worth sending with three" do
      create_list(:person, 3, programme: "se")

      expect(described_class.new(student, since: 1.day.ago).payload).to be_worth_sending
    end
  end
end
