require "rails_helper"

RSpec.describe City do
  describe "validations" do
    it { is_expected.to validate_presence_of(:name) }
    it { is_expected.to validate_presence_of(:country_code) }

    it "requires coordinates, because the map (P1-4) has nothing to plot without them" do
      expect(build(:city, lat: nil, lng: nil)).not_to be_valid
    end

    it "rejects coordinates outside the actual planet" do
      expect(build(:city, lat: 91)).not_to be_valid
      expect(build(:city, lat: -91)).not_to be_valid
      expect(build(:city, lng: 181)).not_to be_valid
      expect(build(:city, lng: -181)).not_to be_valid
    end

    it "allows the same city name in different countries" do
      create(:city, name: "Cambridge", country_code: "GB")

      expect(build(:city, name: "Cambridge", country_code: "US")).to be_valid
    end

    it "refuses the same city twice in one country" do
      create(:city, name: "Berlin", country_code: "DE")

      expect { create(:city, name: "Berlin", country_code: "DE") }
        .to raise_error(ActiveRecord::RecordInvalid)
    end

    it "stores the country code uppercase however it was given" do
      expect(create(:city, country_code: "de").country_code).to eq("DE")
    end
  end

  describe ".search" do
    before do
      create(:city, name: "Berlin", country_code: "DE", country: "Germany")
      create(:city, name: "Bern", country_code: "CH", country: "Switzerland")
      create(:city, name: "Munich", country_code: "DE", country: "Germany")
    end

    it "matches on a prefix, which is what an autocomplete needs" do
      expect(City.search("Ber").pluck(:name)).to contain_exactly("Berlin", "Bern")
    end

    it "is case-insensitive, and ranks the prefix match first" do
      # "Bern" is a legitimate trigram near-miss for "berl", so it may also come
      # back — what matters is that the exact prefix match leads.
      expect(City.search("berl").first.name).to eq("Berlin")
    end

    it "tolerates a typo, so 'Munch' still finds Munich" do
      expect(City.search("Munch").pluck(:name)).to include("Munich")
    end

    it "returns nothing for a blank query rather than the whole table" do
      expect(City.search("")).to be_empty
      expect(City.search(nil)).to be_empty
    end
  end

  describe "#label" do
    it "reads the way a person would write it" do
      city = build(:city, name: "Berlin", country: "Germany")

      expect(city.label).to eq("Berlin, Germany")
    end
  end
end
