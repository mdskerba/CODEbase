require "rails_helper"

# P0-4 AC 5 / story 13: "a null result should not end the session."
RSpec.describe Search::ZeroResultAdvisor do
  # Paused, so the viewer does not fall into the student/alumnus buckets the
  # examples below count. A viewer is a member and legitimately shows up in
  # their own searches; that just makes the arithmetic here harder to read.
  let(:viewer) { create(:person, status: "paused") }

  def advise(**filters)
    described_class.new(viewer: viewer, filters: Search::Filters.new(filters)).call
  end

  describe "naming the most restrictive filter" do
    before do
      # 5 SE people, 1 DDI person. Narrowing to DDI+SE is impossible, but the
      # facet that costs the most is the programme one.
      create_list(:person, 5, programme: "se", status: "student")
      create(:person, programme: "ddi", status: "alumnus")
    end

    it "names the facet whose removal recovers the most results" do
      advice = advise(programmes: [ "ddi" ], statuses: [ "student" ])

      expect(advice.loosen_facet).to eq(:programmes)
      expect(advice.loosen_label).to eq("programme")
    end

    it "reports how many results loosening would recover" do
      advice = advise(programmes: [ "ddi" ], statuses: [ "student" ])

      expect(advice.recovered_count).to eq(5)
    end

    it "computes the answer rather than guessing" do
      # Reverse the population and the advice should reverse too.
      Person.destroy_all
      create_list(:person, 4, programme: "ddi", status: "alumnus")
      create(:person, programme: "se", status: "student")

      advice = advise(programmes: [ "se" ], statuses: [ "alumnus" ])

      expect(advice.loosen_facet).to eq(:programmes)
      expect(advice.recovered_count).to eq(4)
    end

    it "says nothing when dropping any single facet still finds nothing" do
      Person.where.not(id: viewer.id).destroy_all

      # Nobody is an alumnus and nobody is on DDI, so neither facet is the one
      # standing in the way — there is simply nothing to find.
      advice = advise(programmes: [ "ddi" ], statuses: [ "alumnus" ])

      expect(advice.loosen_facet).to be_nil
      expect(advice.recovered_count).to be_nil
    end
  end

  describe "offering the nearest tag" do
    before do
      Tag.normalize_and_find_or_create("Kubernetes", kind: "tech")
      Tag.normalize_and_find_or_create("Machine Learning", kind: "skill")
    end

    it "suggests a close tag for a near-miss query" do
      advice = advise(q: "kubernets")

      expect(advice.nearest_tags.map { |t| t[:slug] }).to include("kubernetes")
    end

    it "returns nothing for a query nothing resembles" do
      advice = advise(q: "zzzzqqqxxx")

      expect(advice.nearest_tags).to be_empty
    end

    it "does not suggest tags when there was no text query at all" do
      advice = advise(programmes: [ "ddi" ])

      expect(advice.nearest_tags).to be_empty
    end
  end

  describe "integration with the query" do
    it "attaches advice only when there really are no results" do
      create(:person, programme: "se", headline: "Findable")

      with_results = Search::Query.call(viewer: viewer, filters: { q: "Findable" })
      without = Search::Query.call(viewer: viewer, filters: { q: "zzzzqqqxxx", programmes: [ "se" ] })

      expect(with_results.advice).to be_nil
      expect(without.advice).to be_present
    end
  end
end
