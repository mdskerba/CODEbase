require "rails_helper"

RSpec.describe Tag do
  describe ".slugify" do
    it "folds case and surrounding space" do
      expect(Tag.slugify("  React  ")).to eq("react")
      expect(Tag.slugify("REACT")).to eq("react")
    end

    it "strips accents so Müller and Muller are the same tag" do
      expect(Tag.slugify("Müller")).to eq("muller")
      expect(Tag.slugify("Café")).to eq("cafe")
    end

    it "collapses internal whitespace into single hyphens" do
      expect(Tag.slugify("Ruby   on  Rails")).to eq("ruby-on-rails")
    end

    it "keeps the punctuation that distinguishes real technology names" do
      expect(Tag.slugify("Node.js")).to eq("node.js")
      expect(Tag.slugify("C++")).to eq("c++")
      expect(Tag.slugify("C#")).to eq("c#")
      expect(Tag.slugify(".NET")).to eq(".net")
    end

    it "drops characters that carry no meaning" do
      expect(Tag.slugify("Design (UX)!")).to eq("design-ux")
    end

    it "returns nil for input with nothing left in it" do
      [ nil, "", "   ", "!!!", "()" ].each do |input|
        expect(Tag.slugify(input)).to be_nil, "expected #{input.inspect} to slugify to nil"
      end
    end
  end

  describe ".normalize_and_find_or_create" do
    it "reuses a curated tag rather than creating a near-duplicate (P0-2 AC 4)" do
      curated = create(:tag, kind: "tech", label: "React", curated: true)

      %w[react REACT React].each do |variant|
        expect(Tag.normalize_and_find_or_create(variant, kind: "tech")).to eq(curated)
      end

      expect(Tag.where(kind: "tech").count).to eq(1)
    end

    it "creates a free tag when nothing matches, and marks it uncurated" do
      tag = Tag.normalize_and_find_or_create("Esoteric Framework", kind: "tech")

      expect(tag).to be_persisted
      expect(tag.curated).to be(false)
      expect(tag.label).to eq("Esoteric Framework")
      expect(tag.slug).to eq("esoteric-framework")
    end

    it "keeps the first label it saw, so casing does not churn per user" do
      Tag.normalize_and_find_or_create("Machine Learning", kind: "skill")
      tag = Tag.normalize_and_find_or_create("machine learning", kind: "skill")

      expect(tag.label).to eq("Machine Learning")
    end

    it "scopes uniqueness to kind: the same word can be a skill and a domain" do
      skill = Tag.normalize_and_find_or_create("Robotics", kind: "skill")
      domain = Tag.normalize_and_find_or_create("Robotics", kind: "domain")

      expect(skill).not_to eq(domain)
    end

    it "returns nil rather than creating an empty tag" do
      expect(Tag.normalize_and_find_or_create("   ", kind: "skill")).to be_nil
      expect(Tag.normalize_and_find_or_create(nil, kind: "skill")).to be_nil
    end

    it "resolves to the canonical tag when the match has been merged away (OQ-5)" do
      canonical = create(:tag, kind: "tech", label: "JavaScript", curated: true)
      create(:tag, kind: "tech", label: "JS", merged_into: canonical)

      expect(Tag.normalize_and_find_or_create("js", kind: "tech")).to eq(canonical)
    end
  end

  describe "#canonical" do
    it "follows a chain of merges" do
      final = create(:tag, kind: "tech", label: "TypeScript")
      middle = create(:tag, kind: "tech", label: "TS", merged_into: final)
      first = create(:tag, kind: "tech", label: "Type Script", merged_into: middle)

      expect(first.canonical).to eq(final)
    end

    it "is itself when nothing was merged" do
      tag = create(:tag)

      expect(tag.canonical).to eq(tag)
    end

    it "does not loop forever if the data is cyclic" do
      a = create(:tag, kind: "tech", label: "A")
      b = create(:tag, kind: "tech", label: "B", merged_into: a)
      a.update_column(:merged_into_id, b.id)

      expect { Timeout.timeout(2) { a.canonical } }.not_to raise_error
    end
  end

  describe "validations" do
    it { is_expected.to validate_presence_of(:label) }

    it "refuses a duplicate slug within a kind" do
      create(:tag, kind: "skill", label: "Design")

      expect { create(:tag, kind: "skill", label: "design") }
        .to raise_error(ActiveRecord::RecordInvalid)
    end

    it "rejects a kind outside the vocabulary as a validation error, not an exception" do
      tag = build(:tag, kind: "nonsense")

      expect(tag).not_to be_valid
      expect(tag.errors[:kind]).to be_present
    end
  end
end
