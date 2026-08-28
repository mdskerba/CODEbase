require "rails_helper"
require Rails.root.join("db/seeds/semesters")
require Rails.root.join("db/seeds/tags")
require Rails.root.join("db/seeds/cities")

# db:seed runs in production. If it is not idempotent it either crashes on the
# second deploy or quietly duplicates the vocabulary that every filter depends on.
RSpec.describe "Vocabulary seeds" do
  let(:silent) { StringIO.new }

  describe Seeds::Semesters do
    it "creates the full range and can be run twice" do
      expect { Seeds::Semesters.call(io: silent) }.to change(Semester, :count).from(0)
      expect { Seeds::Semesters.call(io: silent) }.not_to change(Semester, :count)
    end

    it "seeds semesters that Semester.parse can actually find" do
      Seeds::Semesters.call(io: silent)

      expect(Semester.parse("WS22")).to be_present
      expect(Semester.parse("SS24")).to be_present
    end
  end

  describe Seeds::Tags do
    it "creates the curated vocabulary and can be run twice" do
      expect { Seeds::Tags.call(io: silent) }.to change(Tag, :count).from(0)
      expect { Seeds::Tags.call(io: silent) }.not_to change(Tag, :count)
    end

    it "marks everything it seeds as curated, which is what free text dedupes against" do
      Seeds::Tags.call(io: silent)

      expect(Tag.where(curated: false)).to be_empty
      expect(Tag.kinds.keys).to all(satisfy { |kind| Tag.where(kind: kind).any? })
    end

    it "adopts a free tag a member invented rather than duplicating it" do
      free = Tag.normalize_and_find_or_create("react", kind: "tech")
      expect(free.curated).to be(false)

      Seeds::Tags.call(io: silent)

      expect(Tag.where(kind: "tech", slug: "react").count).to eq(1)
      expect(free.reload).to have_attributes(curated: true, label: "React")
    end
  end

  describe Seeds::Cities do
    it "creates the city list and can be run twice" do
      expect { Seeds::Cities.call(io: silent) }.to change(City, :count).from(0)
      expect { Seeds::Cities.call(io: silent) }.not_to change(City, :count)
    end

    it "includes Berlin, which is the one city this directory cannot do without" do
      Seeds::Cities.call(io: silent)

      expect(City.find_by(name: "Berlin", country_code: "DE")).to be_present
    end

    it "gives every city usable coordinates" do
      Seeds::Cities.call(io: silent)

      expect(City.where(lat: nil).or(City.where(lng: nil))).to be_empty
      expect(City.count).to be > 200
    end
  end
end
