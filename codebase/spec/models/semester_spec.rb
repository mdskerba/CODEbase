require "rails_helper"

RSpec.describe Semester do
  # `parse` is a lookup, not a constructor: semesters are a controlled
  # vocabulary, so a typo must not be able to bring a new one into existence.
  describe ".parse" do
    let!(:ws22) { create(:semester, season: "winter", year: 2022) }
    let!(:ss23) { create(:semester, season: "summer", year: 2023) }

    it "reads the codes people actually type" do
      expect(Semester.parse("WS22")).to eq(ws22)
      expect(Semester.parse("SS23")).to eq(ss23)
    end

    it "is forgiving about case and surrounding space" do
      expect(Semester.parse("  ws22 ")).to eq(ws22)
    end

    it "accepts four-digit years" do
      expect(Semester.parse("WS2022")).to eq(ws22)
    end

    it "returns nil for a well-formed code that no semester matches" do
      expect(Semester.parse("SS99")).to be_nil
    end

    it "returns nil for anything it cannot read, rather than guessing" do
      [ "", "  ", "XX22", "WS", "22", "WS2", nil, "summer 2022" ].each do |input|
        expect(Semester.parse(input)).to be_nil, "expected #{input.inspect} to be unparseable"
      end
    end
  end

  describe "#code" do
    it "round-trips through parse" do
      semester = create(:semester, season: "winter", year: 2022)

      expect(semester.code).to eq("WS22")
      expect(Semester.parse(semester.code)).to eq(semester)
    end
  end

  describe "#label" do
    it "spans two calendar years for a winter semester, because it does" do
      expect(build(:semester, season: "winter", year: 2022).label).to eq("Winter 2022/23")
    end

    it "names a single year for a summer semester" do
      expect(build(:semester, season: "summer", year: 2023).label).to eq("Summer 2023")
    end
  end

  describe "ordering" do
    it "puts summer before winter within the same year" do
      summer = create(:semester, season: "summer", year: 2022)
      winter = create(:semester, season: "winter", year: 2022)

      expect([ winter, summer ].sort).to eq([ summer, winter ])
    end

    it "orders across years" do
      ws21 = create(:semester, season: "winter", year: 2021)
      ss22 = create(:semester, season: "summer", year: 2022)
      ws22 = create(:semester, season: "winter", year: 2022)

      expect([ ws22, ss22, ws21 ].sort).to eq([ ws21, ss22, ws22 ])
    end

    it "exposes the same order in SQL, so cohort filters and profile display agree" do
      ws21 = create(:semester, season: "winter", year: 2021)
      ss22 = create(:semester, season: "summer", year: 2022)

      expect(Semester.chronological.to_a).to eq([ ws21, ss22 ])
    end
  end

  describe "validations" do
    it { is_expected.to validate_presence_of(:year) }

    it "refuses duplicates, since cohort is a shared vocabulary" do
      create(:semester, season: "winter", year: 2022)

      expect { create(:semester, season: "winter", year: 2022) }
        .to raise_error(ActiveRecord::RecordInvalid)
    end

    it "rejects years outside anything the university could plausibly mean" do
      expect(build(:semester, year: 1900)).not_to be_valid
      expect(build(:semester, year: 2200)).not_to be_valid
    end
  end

  describe "#current?" do
    it "is true when today falls inside the semester" do
      semester = build(:semester, starts_on: Date.current - 10, ends_on: Date.current + 10)

      expect(semester).to be_current
    end

    it "is false once it has ended" do
      semester = build(:semester, starts_on: Date.current - 200, ends_on: Date.current - 100)

      expect(semester).not_to be_current
    end
  end
end
