require "rails_helper"

# OQ-3 is unresolved and belongs to university IT. These specs pin down the
# behaviour under BOTH answers, so whichever one comes back is a configuration
# change rather than a rewrite.
RSpec.describe Enrolment do
  after { described_class.source = nil }

  describe "the default (OQ-3 answered 'no', or not yet answered)" do
    it "knows nothing and changes nothing" do
      person = create(:person, programme: nil, cohort: nil)

      described_class.apply_to(person, email: "someone@code.berlin")

      expect(person.programme).to be_nil
      expect(person.cohort).to be_nil
      expect(person.status_source).to eq("self_declared")
    end
  end

  describe "when a real source is wired in (OQ-3 answered 'yes')" do
    let(:cohort) { create(:semester, season: "winter", year: 2022) }

    let(:authoritative_source) do
      Class.new(Enrolment::Source) do
        def find_by_email(_email)
          Enrolment::Source::Record.new(
            programme: "se", cohort_code: "WS22", status: "alumnus"
          )
        end

        def authoritative? = true
      end.new
    end

    before { cohort }

    it "fills in what the member has not answered" do
      described_class.source = authoritative_source
      person = create(:person, programme: nil, cohort: nil)

      described_class.apply_to(person, email: "someone@code.berlin")

      expect(person.programme).to eq("se")
      expect(person.cohort).to eq(cohort)
    end

    it "marks status as derived rather than self-declared" do
      described_class.source = authoritative_source
      person = create(:person)

      described_class.apply_to(person, email: "someone@code.berlin")

      expect(person.status).to eq("alumnus")
      expect(person.status_source).to eq("enrolment_record")
    end
  end

  describe "a non-authoritative source" do
    let(:guessing_source) do
      Class.new(Enrolment::Source) do
        def find_by_email(_email)
          Enrolment::Source::Record.new(programme: "bme", status: "alumnus")
        end
      end.new
    end

    # The failure mode this guards against: a partial or stale feed silently
    # overwriting what someone typed about themselves.
    it "never overwrites what the member said about themselves" do
      described_class.source = guessing_source
      person = create(:person, programme: "se")

      described_class.apply_to(person, email: "someone@code.berlin")

      expect(person.programme).to eq("se")
    end

    it "does not touch status at all" do
      described_class.source = guessing_source
      person = create(:person, status: "student")

      described_class.apply_to(person, email: "someone@code.berlin")

      expect(person.status).to eq("student")
      expect(person.status_source).to eq("self_declared")
    end

    it "still fills a genuinely empty field" do
      described_class.source = guessing_source
      person = create(:person, programme: nil)

      described_class.apply_to(person, email: "someone@code.berlin")

      expect(person.programme).to eq("bme")
    end
  end
end
