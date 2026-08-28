require "rails_helper"

RSpec.describe Search::Query do
  let(:student) { create(:person, status: "student", full_name: "Student Viewer") }
  let(:alumnus) { create(:person, status: "alumnus", full_name: "Alumna Viewer") }

  def search(viewer: student, **filters)
    described_class.call(viewer: viewer, filters: filters)
  end

  describe "one query, two result groups" do
    it "returns matching people and matching projects together" do
      create(:person, full_name: "Ada Kubernetes", headline: "Runs clusters")
      create(:project, title: "Kubernetes dashboard", one_liner: "A dashboard.")

      result = search(q: "kubernetes")

      expect(result.people.map(&:full_name)).to include("Ada Kubernetes")
      expect(result.projects.map(&:title)).to include("Kubernetes dashboard")
    end
  end

  describe "visibility (AC 6)" do
    # The guarantee the two-document design exists for.
    it "does not match a hidden field, for anyone" do
      create(:person, full_name: "Hidden Bio Person", bio: "Zephyrquux methodology",
        field_visibility: { "bio" => "hidden" })

      expect(search(q: "zephyrquux").people).to be_empty
      expect(search(viewer: alumnus, q: "zephyrquux").people).to be_empty
    end

    it "does not match an alumni-only field for a current student" do
      create(:person, full_name: "Alumni Field Person", bio: "Zephyrquux methodology",
        field_visibility: { "bio" => "alumni_only" })

      expect(search(q: "zephyrquux").people).to be_empty
    end

    it "does match an alumni-only field for an alumnus" do
      create(:person, full_name: "Alumni Field Person", bio: "Zephyrquux methodology",
        field_visibility: { "bio" => "alumni_only" })

      expect(search(viewer: alumnus, q: "zephyrquux").people.map(&:full_name))
        .to include("Alumni Field Person")
    end

    it "still finds people by name when everything else is hidden" do
      create(:person, full_name: "Findable Byname",
        field_visibility: { "bio" => "hidden", "headline" => "hidden" })

      expect(search(q: "Findable").people.map(&:full_name)).to include("Findable Byname")
    end

    it "excludes suspended members" do
      create(:person, :suspended, full_name: "Suspended Zephyrquux")

      expect(search(q: "zephyrquux").people).to be_empty
    end

    it "excludes private projects" do
      create(:project, :private_project, title: "Secret Zephyrquux")

      expect(search(q: "zephyrquux").projects).to be_empty
    end

    it "hides alumni-only projects from a current student" do
      create(:project, :alumni_only, title: "Alumni Zephyrquux")

      expect(search(q: "zephyrquux").projects).to be_empty
      expect(search(viewer: alumnus, q: "zephyrquux").projects.map(&:title))
        .to include("Alumni Zephyrquux")
    end
  end

  describe "typo tolerance (AC 3)" do
    it "finds a name misspelled by one character" do
      create(:person, full_name: "Markuss Skerba")

      expect(search(q: "Markus Skerba").people.map(&:full_name)).to include("Markuss Skerba")
    end

    it "finds a tag misspelled by one character" do
      person = create(:person, full_name: "Tagged Person")
      person.taggings.create!(tag: Tag.normalize_and_find_or_create("Kubernetes", kind: "tech"))

      expect(search(q: "kubernets").people.map(&:full_name)).to include("Tagged Person")
    end

    it "matches across an accent difference" do
      create(:person, full_name: "Jürgen Müller")

      expect(search(q: "Jurgen Muller").people.map(&:full_name)).to include("Jürgen Müller")
    end
  end

  describe "facet combination (AC 2)" do
    let!(:se_react) do
      create(:person, full_name: "SE React", programme: "se").tap do |p|
        p.taggings.create!(tag: Tag.normalize_and_find_or_create("React", kind: "tech"))
      end
    end

    let!(:se_rust) do
      create(:person, full_name: "SE Rust", programme: "se").tap do |p|
        p.taggings.create!(tag: Tag.normalize_and_find_or_create("Rust", kind: "tech"))
      end
    end

    let!(:ddi_react) do
      create(:person, full_name: "DDI React", programme: "ddi").tap do |p|
        p.taggings.create!(tag: Tag.normalize_and_find_or_create("React", kind: "tech"))
      end
    end

    it "ORs within a facet type" do
      names = search(skills: %w[react rust]).people.map(&:full_name)

      expect(names).to include("SE React", "SE Rust", "DDI React")
    end

    it "ANDs across facet types" do
      names = search(programmes: [ "se" ], skills: %w[react rust]).people.map(&:full_name)

      expect(names).to include("SE React", "SE Rust")
      expect(names).not_to include("DDI React")
    end

    it "filters on a single facet" do
      expect(search(programmes: [ "ddi" ]).people.map(&:full_name)).to eq([ "DDI React" ])
    end
  end

  describe "looking_for" do
    it "matches an array overlap" do
      create(:person, full_name: "Seeking Cofounder", looking_for: [ "co-founder", "testers" ])
      create(:person, full_name: "Seeking Nothing", looking_for: [ "nothing-right-now" ])

      names = search(looking_for: [ "co-founder" ]).people.map(&:full_name)

      expect(names).to include("Seeking Cofounder")
      expect(names).not_to include("Seeking Nothing")
    end
  end

  describe "can_help_with, which is what makes a result actionable" do
    it "matches on a partial phrase" do
      create(:person, full_name: "Helpful Person", can_help_with: [ "German freelancing law" ])

      expect(search(can_help_with: "freelanc").people.map(&:full_name)).to include("Helpful Person")
    end
  end

  describe "ranking" do
    it "puts a profile with a headline above one without" do
      create(:person, full_name: "Zephyrquux Nobody", headline: nil)
      create(:person, full_name: "Zephyrquux Somebody", headline: "Zephyrquux specialist")

      expect(search(q: "zephyrquux").people.first.full_name).to eq("Zephyrquux Somebody")
    end

    # P0-7 AC 3: a stale profile is demoted, never hidden.
    it "demotes a stale profile but still returns it" do
      fresh = create(:person, full_name: "Zephyrquux Fresh", headline: "Zephyrquux one")
      stale = create(:person, full_name: "Zephyrquux Stale", headline: "Zephyrquux two")
      stale.update_columns(freshness_confirmed_at: 20.months.ago)
      fresh.update_columns(freshness_confirmed_at: 1.day.ago)

      names = search(q: "zephyrquux").people.map(&:full_name)

      expect(names).to include("Zephyrquux Stale")
      expect(names.index("Zephyrquux Fresh")).to be < names.index("Zephyrquux Stale")
    end
  end

  describe "the empty query" do
    it "returns the listed population rather than nothing" do
      create_list(:person, 3)

      expect(search.people.count).to be >= 3
    end
  end

  describe "counts" do
    it "reports totals beyond the page limit" do
      create_list(:person, 5, headline: "Zephyrquux")

      result = described_class.call(viewer: student, filters: { q: "zephyrquux" }, limit: 2)

      expect(result.people.size).to eq(2)
      expect(result.people_count).to eq(5)
    end
  end
end
