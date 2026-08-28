require "rails_helper"

# These rules are asserted against the DATABASE, not against the model.
#
# Same reasoning as admin_audit_event_spec: a validation is a courtesy to a
# form, and a constraint is what actually holds when a console, a migration or a
# future code path goes round the model. The rule that matters most here — that
# a natural person cannot be the subject of a rating — is the entire
# data-protection argument for the feature, so it is enforced in the one place
# nothing can bypass.
RSpec.describe InvestorRating do
  let(:investor) { create(:investor) }
  let(:author) { create(:person) }

  describe "the subject of a rating" do
    it "cannot be an individual angel, and the database is what refuses" do
      angel = create(:investor, :angel)
      rating = build(:investor_rating, investor: angel, author: author)

      expect {
        rating.save!(validate: false)
      }.to raise_error(ActiveRecord::StatementInvalid, /investor_ratings_subject_is_not_a_natural_person/)
    end

    it "also refuses at the model layer, so the form sees an error rather than a 500" do
      angel = create(:investor, :angel)
      rating = build(:investor_rating, investor: angel, author: author)

      expect(rating).not_to be_valid
      expect(rating.errors[:investor].join).to match(/individual people, not firms/)
    end

    # Demoting a rated firm to an individual would orphan the ratings against a
    # natural person. The composite key refuses the update rather than letting it
    # happen quietly.
    it "cannot be changed to an individual once it has been rated" do
      create(:investor_rating, investor: investor, author: author)

      expect {
        investor.update!(kind: "angel")
      }.to raise_error(ActiveRecord::StatementInvalid)
    end
  end

  describe "one rating per member per investor" do
    it "is enforced by a unique index, not only by the validation" do
      create(:investor_rating, investor: investor, author: author)
      second = build(:investor_rating, investor: investor, author: author)

      expect {
        second.save!(validate: false)
      }.to raise_error(ActiveRecord::RecordNotUnique)
    end

    it "reports it as a form error on the ordinary path" do
      create(:investor_rating, investor: investor, author: author)
      second = build(:investor_rating, investor: investor, author: author)

      expect(second).not_to be_valid
      expect(second.errors[:author_id].join).to match(/already rated/)
    end

    it "allows the same member to rate a different investor" do
      create(:investor_rating, investor: investor, author: author)

      expect(build(:investor_rating, investor: create(:investor), author: author)).to be_valid
    end
  end

  describe "score bounds" do
    InvestorRating::AXES.each do |axis|
      it "refuses #{axis} above 5 in the database" do
        rating = build(:investor_rating, investor: investor, author: author, axis => 6)

        expect {
          rating.save!(validate: false)
        }.to raise_error(ActiveRecord::StatementInvalid, /investor_ratings_#{axis}_in_range/)
      end

      it "refuses #{axis} below 1 in the database" do
        rating = build(:investor_rating, investor: investor, author: author, axis => 0)

        expect {
          rating.save!(validate: false)
        }.to raise_error(ActiveRecord::StatementInvalid, /investor_ratings_#{axis}_in_range/)
      end
    end

    it "allows an optional axis to be left blank" do
      expect(build(:investor_rating, investor: investor, author: author,
        terms_fairness: nil)).to be_valid
    end

    it "requires an overall score" do
      expect(build(:investor_rating, investor: investor, author: author, overall: nil)).not_to be_valid
    end
  end

  describe "the interaction a rating rests on" do
    it "requires a date" do
      expect(build(:investor_rating, investor: investor, author: author,
        interaction_at: nil)).not_to be_valid
    end

    it "refuses a date in the future, which describes something that has not happened" do
      rating = build(:investor_rating, investor: investor, author: author,
        interaction_at: Date.current + 1)

      expect(rating).not_to be_valid
      expect(rating.errors[:interaction_at].join).to match(/future/)
    end

    it "requires a kind from the fixed list" do
      expect(build(:investor_rating, investor: investor, author: author,
        interaction_kind: "vibes")).not_to be_valid
    end

    # A full date plus an attributed author plus a named firm identifies the
    # other side of the table on a campus this size.
    it "reports the period as a month and year, never a day" do
      rating = build(:investor_rating, interaction_at: Date.new(2026, 3, 17))

      expect(rating.interaction_period).to eq("March 2026")
    end
  end

  describe "body length" do
    it "is capped in the database at the same 2000 as a bio and a report" do
      rating = build(:investor_rating, investor: investor, author: author, body: "x" * 2001)

      expect {
        rating.save!(validate: false)
      }.to raise_error(ActiveRecord::StatementInvalid, /investor_ratings_body_length/)
    end
  end

  describe "#editable_by?" do
    it "is true for the author" do
      rating = create(:investor_rating, investor: investor, author: author)

      expect(rating.editable_by?(author)).to be(true)
    end

    it "is false for anybody else" do
      rating = create(:investor_rating, investor: investor, author: author)

      expect(rating.editable_by?(create(:person))).to be(false)
    end

    it "is false once a moderator has hidden it, including for the author" do
      rating = create(:investor_rating, :hidden, investor: investor, author: author)

      expect(rating.editable_by?(author)).to be(false)
    end
  end
end
