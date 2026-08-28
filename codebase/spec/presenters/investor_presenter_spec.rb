require "rails_helper"

# The aggregate threshold, walked exhaustively rather than sampled.
#
# Same discipline as person_presenter_spec: the failure mode here is one
# forgotten branch, and a spec that checks "0 ratings" and "lots of ratings"
# would pass against an implementation that published an average at two.
RSpec.describe InvestorPresenter do
  let(:viewer) { create(:person) }
  let(:investor) { create(:investor) }

  def rate!(count, **attributes)
    count.times { create(:investor_rating, investor: investor, author: create(:person, :rates_investors), **attributes) }
  end

  def payload
    described_class.new(investor.reload, viewer: viewer).as_json
  end

  describe "the minimum before an average is published" do
    it "is three, and changing it is a product decision rather than a tweak" do
      expect(described_class::MIN_RATINGS_FOR_AGGREGATE).to eq(3)
    end

    (0..described_class::MIN_RATINGS_FOR_AGGREGATE - 1).each do |count|
      it "publishes no aggregate at #{count} rating#{'s' unless count == 1}" do
        rate!(count)

        expect(payload[:aggregate]).to be_nil
        expect(payload[:ratingCount]).to eq(count)
      end
    end

    it "publishes an aggregate at exactly the threshold" do
      rate!(described_class::MIN_RATINGS_FOR_AGGREGATE, overall: 4)

      expect(payload[:aggregate]).to include(count: 3, overall: 4.0)
    end

    it "keeps publishing above the threshold" do
      rate!(described_class::MIN_RATINGS_FOR_AGGREGATE + 1, overall: 4)

      expect(payload.dig(:aggregate, :count)).to eq(4)
    end

    # The key that is absent, not the value that is zero. A client cannot
    # accidentally render a partial average it was never sent.
    it "omits the key entirely below the threshold rather than sending a null" do
      rate!(2)

      expect(payload).not_to have_key(:aggregate)
    end
  end

  describe "which ratings count towards it" do
    it "ignores withdrawn ratings" do
      rate!(2)
      rate!(2, state: "withdrawn")

      expect(payload[:aggregate]).to be_nil
      expect(payload[:ratingCount]).to eq(2)
    end

    it "ignores ratings hidden by a moderator" do
      rate!(2)
      rate!(1, state: "hidden_by_moderator")

      expect(payload[:aggregate]).to be_nil
    end

    it "counts a withdrawn rating again once it is restored" do
      rate!(2)
      withdrawn = create(:investor_rating, :withdrawn, investor: investor, author: create(:person, :rates_investors))

      expect(payload[:aggregate]).to be_nil

      withdrawn.update!(state: "published")

      expect(payload.dig(:aggregate, :count)).to eq(3)
    end
  end

  # An optional axis carries its own threshold. Three ratings overall does not
  # license publishing the one person who happened to score "terms fairness" —
  # that is the single-rating problem wearing the aggregate's clothes.
  describe "optional axes" do
    it "withholds an axis only two people answered, while publishing the overall" do
      rate!(3, overall: 4)
      investor.ratings.first.update!(terms_fairness: 1)
      investor.ratings.second.update!(terms_fairness: 2)

      axes = payload.dig(:aggregate, :axes) || []

      expect(payload.dig(:aggregate, :overall)).to eq(4.0)
      expect(axes.map { |axis| axis[:axis] }).not_to include("terms_fairness")
    end

    it "publishes an axis once enough people have answered it" do
      rate!(3, overall: 4, responsiveness: 2)

      axis = payload.dig(:aggregate, :axes).find { |a| a[:axis] == "responsiveness" }

      expect(axis).to include(value: 2.0, count: 3)
    end

    it "applies the same rule to would-work-with-again" do
      rate!(3, overall: 4)
      investor.ratings.first.update!(would_work_with_again: true)

      expect(payload.dig(:aggregate, :wouldWorkWithAgain)).to be_nil

      investor.ratings.second.update!(would_work_with_again: true)
      investor.ratings.third.update!(would_work_with_again: false)

      expect(payload.dig(:aggregate, :wouldWorkWithAgain)).to eq(yes: 2, of: 3)
    end
  end

  describe "visibility of the investor itself" do
    it "is nil for a signed-out viewer" do
      expect(described_class.new(investor, viewer: nil).as_json).to be_nil
    end

    it "hides a proposed entry from ordinary members" do
      proposed = create(:investor, :proposed)

      expect(described_class.new(proposed, viewer: viewer).as_json).to be_nil
    end

    it "shows a proposed entry to a moderator, who has to act on it" do
      proposed = create(:investor, :proposed)
      moderator = create(:person).tap { |p| p.grant_role!("moderator") }

      expect(described_class.new(proposed, viewer: moderator).as_json).to include(state: "proposed")
    end
  end

  describe "rateability" do
    it "reports a firm as rateable" do
      expect(payload[:rateable]).to be(true)
    end

    # Computed from `kind`, never read from the column the trigger maintains, so
    # an in-memory record cannot answer with a stale boolean.
    it "reports an individual angel as not rateable, from the kind rather than the column" do
      angel = build(:investor, :angel)
      angel.rateable = true

      expect(angel.rateable?).to be(false)
    end
  end
end
