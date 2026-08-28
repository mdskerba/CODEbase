require "rails_helper"

RSpec.describe "Investors", type: :request do
  let(:member) { create(:person) }
  let(:investor) { create(:investor, name: "Cherry Ventures") }

  def rating_attributes(**overrides)
    {
      interaction_kind: "pitched",
      interaction_at: 2.months.ago.to_date.to_s,
      overall: 4
    }.merge(overrides)
  end

  before { sign_in_as(member) }

  describe "the index" do
    it "lists published investors" do
      investor
      create(:investor, :proposed, name: "Not Yet Published")

      get investors_path

      expect(response.body).to include("Cherry Ventures")
      expect(response.body).not_to include("Not Yet Published")
    end

    it "finds an investor by name despite a typo, like the rest of the app" do
      investor

      get investors_path, params: { q: "Cheery Ventures" }

      expect(response.body).to include("Cherry Ventures")
    end

    it "filters by stage" do
      investor.update!(stages: %w[seed])
      create(:investor, name: "Growth Only", stages: %w[growth])

      get investors_path, params: { stage: [ "seed" ] }

      expect(response.body).to include("Cherry Ventures")
      expect(response.body).not_to include("Growth Only")
    end

    # Kind and stage are filters, not search terms. Indexing them made the
    # search box nearly useless: "seed" matched 33 of 34 investors and "venture"
    # 25 of 34. Both were technically correct, which is the problem — a term
    # that matches most of the corpus cannot rank anything.
    describe "terms that are really filter values" do
      before do
        create(:investor, name: "Northzone", kind: "fund", stages: %w[seed series_a],
          one_liner: "European fund investing from seed to growth.")
        create(:investor, name: "Quiet Partners", kind: "fund", stages: %w[seed],
          one_liner: "Backs technical founders in the first year.")
        create(:investor, name: "Heisenbug Accelerator", kind: "accelerator", stages: %w[pre_seed],
          one_liner: "A fixed-term programme.")
      end

      it "does not match every seed investor just because they invest at seed" do
        get investors_path, params: { q: "seed" }

        # Northzone says "seed" in its own one-liner; Quiet Partners only has
        # the stage set, and must not be dragged in by it.
        expect(response.body).to include("Northzone")
        expect(response.body).not_to include("Quiet Partners")
      end

      it "does not match every fund just because they are a venture fund" do
        get investors_path, params: { q: "venture" }

        expect(response.body).not_to include("Quiet Partners")
      end

      it "still finds a firm by its own name" do
        get investors_path, params: { q: "Quiet" }

        expect(response.body).to include("Quiet Partners")
      end

      it "still finds a firm by its sector tag" do
        investor.taggings.create!(tag: Tag.normalize_and_find_or_create("Fintech", kind: "domain"))
        Search::DocumentBuilder.new(investor.reload).call

        get investors_path, params: { q: "fintech" }

        expect(response.body).to include("Cherry Ventures")
      end

      # The cost of the exclusion, paid back: point at the filter that answers
      # what they actually typed.
      #
      # Asserted against the Inertia props, not the body. The prompt is rendered
      # by React in the browser, so a body assertion would pass whatever the
      # server did — and its negation would pass always.
      it "offers the matching filter when the query is a type" do
        get investors_path, params: { q: "accelerator" }

        expect(inertia_props["facetSuggestion"]).to include(
          "param" => "kind", "value" => "accelerator", "label" => "Accelerator", "count" => 1
        )
      end

      it "offers the matching filter for a plural, too" do
        get investors_path, params: { q: "accelerators" }

        expect(inertia_props.dig("facetSuggestion", "value")).to eq("accelerator")
      end

      it "offers a stage filter as readily as a type one" do
        get investors_path, params: { q: "pre-seed" }

        expect(inertia_props.dig("facetSuggestion", "param")).to eq("stage")
        expect(inertia_props.dig("facetSuggestion", "value")).to eq("pre_seed")
      end

      # "seedcamp" is a name, not a request to filter by stage.
      it "does not offer a filter for a word that merely contains one" do
        get investors_path, params: { q: "seedcamp" }

        expect(inertia_props["facetSuggestion"]).to be_nil
      end

      it "does not offer a filter that is already applied" do
        get investors_path, params: { q: "accelerator", kind: [ "accelerator" ] }

        expect(inertia_props["facetSuggestion"]).to be_nil
      end

      it "offers nothing for an ordinary search term" do
        get investors_path, params: { q: "Quiet" }

        expect(inertia_props["facetSuggestion"]).to be_nil
      end
    end

    # Overlap, not "minimum is below". A fund writing 500k-2m is a match for a
    # founder raising 1m even though its floor is not.
    it "matches a cheque size against the whole range rather than the floor" do
      investor.update!(cheque_min_eur: 500_000, cheque_max_eur: 2_000_000)
      create(:investor, name: "Too Small", cheque_min_eur: 10_000, cheque_max_eur: 50_000)

      get investors_path, params: { cheque: 1_000_000 }

      expect(response.body).to include("Cherry Ventures")
      expect(response.body).not_to include("Too Small")
    end
  end

  describe "the profile" do
    it "follows a merge, so a bookmarked URL lands on the surviving entry" do
      survivor = create(:investor, name: "Cherry")
      investor.merge_into!(survivor)

      get investor_path(investor.slug)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Cherry")
    end

    it "404s a proposed entry for an ordinary member" do
      proposed = create(:investor, :proposed)

      get investor_path(proposed.slug)

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "adding a rating" do
    it "requires consent to publish under one's own name before the first rating" do
      post investor_ratings_path(investor), params: { investor_rating: rating_attributes }

      expect(InvestorRating.count).to eq(0)
      expect(flash[:alert]).to match(/published under your name/)
    end

    it "records the consent and the rating together when consent is given" do
      post investor_ratings_path(investor),
        params: { consent: "1", investor_rating: rating_attributes }

      expect(Consent.granted?(member, "investor_ratings")).to be(true)
      expect(investor.ratings.published.count).to eq(1)
    end

    context "with consent already recorded" do
      before { Consent.record!(person: member, purpose: "investor_ratings", granted: true) }

      it "refuses a rating with no stated interaction" do
        post investor_ratings_path(investor),
          params: { investor_rating: rating_attributes(interaction_kind: "") }

        expect(InvestorRating.count).to eq(0)
      end

      it "refuses a second rating of the same investor by the same member" do
        create(:investor_rating, investor: investor, author: member)

        post investor_ratings_path(investor), params: { investor_rating: rating_attributes }

        expect(investor.ratings.count).to eq(1)
      end

      it "refuses a rating of an individual angel" do
        angel = create(:investor, :angel)

        post investor_ratings_path(angel), params: { investor_rating: rating_attributes }

        expect(InvestorRating.count).to eq(0)
      end

      # The radio groups use 0 for "not selected". The database has no such
      # concept, and a 0 arriving as a score would otherwise be a validation
      # error the member cannot act on — they left it blank on purpose.
      it "reads a zero on an optional axis as 'left blank' rather than as a score" do
        post investor_ratings_path(investor),
          params: { investor_rating: rating_attributes(responsiveness: 0, terms_fairness: 3) }

        expect(InvestorRating.last).to have_attributes(responsiveness: nil, terms_fairness: 3)
      end

      it "records the metric event the feature's kill criterion is measured from" do
        expect {
          post investor_ratings_path(investor), params: { investor_rating: rating_attributes }
        }.to change { Event.named(Event::INVESTOR_RATING_SUBMITTED).count }.by(1)
      end

      # The field is otherwise a way to attach somebody else's startup to your
      # own account of a meeting.
      it "drops a project the member is not a member of" do
        someone_elses = create(:project)

        post investor_ratings_path(investor),
          params: { investor_rating: rating_attributes(project_id: someone_elses.id) }

        expect(InvestorRating.last.project_id).to be_nil
      end

      it "keeps a project the member is actually on" do
        own = create(:project, created_by: member)

        post investor_ratings_path(investor),
          params: { investor_rating: rating_attributes(project_id: own.id) }

        expect(InvestorRating.last.project_id).to eq(own.id)
      end
    end
  end

  describe "editing and withdrawing" do
    let!(:own) { create(:investor_rating, investor: investor, author: member, overall: 2) }

    # Submit is gated on a date being present, so without a machine-readable
    # one the author could not save an edit at all without retyping it. The
    # formatted "July 2024" cannot prefill an <input type="month">.
    it "sends the date in a form the edit field can prefill" do
      own.update!(interaction_at: Date.new(2024, 7, 11))

      payload = InvestorRatingPresenter.new(own, viewer: member).as_json

      expect(payload[:interactionMonth]).to eq("2024-07")
      expect(payload[:interactionPeriod]).to eq("July 2024")
    end

    it "lets the author edit their own" do
      patch investor_rating_path(investor, own), params: { investor_rating: { overall: 5 } }

      expect(own.reload.overall).to eq(5)
    end

    it "404s an attempt to edit somebody else's" do
      theirs = create(:investor_rating, investor: create(:investor), author: create(:person, :rates_investors))

      patch investor_rating_path(theirs.investor, theirs), params: { investor_rating: { overall: 1 } }

      expect(response).to have_http_status(:not_found)
      expect(theirs.reload.overall).not_to eq(1)
    end

    it "withdraws rather than deletes, so the author can restore it" do
      delete investor_rating_path(investor, own)

      expect(own.reload.state).to eq("withdrawn")
      expect(InvestorRating.exists?(own.id)).to be(true)
    end

    it "refuses to let an author edit around a moderator's takedown" do
      own.update!(state: "hidden_by_moderator", moderation_note: "Named an individual.")

      patch investor_rating_path(investor, own), params: { investor_rating: { state: "published" } }

      expect(own.reload.state).to eq("hidden_by_moderator")
    end

    it "refuses to let a member set the moderator state directly" do
      patch investor_rating_path(investor, own),
        params: { investor_rating: { state: "hidden_by_moderator" } }

      expect(own.reload.state).to eq("published")
    end
  end

  describe "suggesting an investor" do
    it "lands as a proposal rather than published" do
      post investors_path, params: { investor: { name: "New Fund", kind: "fund" } }

      expect(Investor.find_by(name: "New Fund")).to have_attributes(
        state: "proposed", curated: false, proposed_by_id: member.id
      )
    end

    # A suggestion used to vanish on submit: it landed in `proposed`, the
    # presenter returned nil to everyone but a moderator, and the member got a
    # flash and no way to tell whether it had been published, refused, or
    # forgotten.
    describe "watching your own suggestion" do
      let!(:mine) { create(:investor, :proposed, name: "My Fund", proposed_by: member) }
      let!(:theirs) { create(:investor, :proposed, name: "Their Fund", proposed_by: create(:person)) }

      def my_suggestions
        inertia_props["mySuggestions"]
      end

      it "lists it on the index with its status" do
        get investors_path

        expect(my_suggestions.map { |s| s["name"] }).to eq([ "My Fund" ])
        expect(my_suggestions.first.dig("review", "outcome")).to eq("pending")
      end

      it "shows nobody else's" do
        get investors_path

        expect(my_suggestions.map { |s| s["name"] }).not_to include("Their Fund")
      end

      # Mixed into the results it would read as published to the very person who
      # needs to know it is not.
      it "keeps it out of the main result list" do
        get investors_path

        expect(inertia_props["investors"].map { |i| i["name"] }).not_to include("My Fund")
        expect(response.body).not_to include("Their Fund")
      end

      it "lets the proposer open it" do
        get investor_path(mine.slug)

        expect(response).to have_http_status(:ok)
        expect(inertia_props.dig("investor", "review", "outcome")).to eq("pending")
      end

      it "still 404s it for everybody else" do
        get investor_path(theirs.slug)

        expect(response).to have_http_status(:not_found)
      end

      it "reports it as published once a moderator publishes it" do
        mine.update!(state: "published")

        get investors_path

        expect(my_suggestions.first.dig("review", "outcome")).to eq("published")
      end

      it "reports a decline, with the reason the moderator gave" do
        mine.update!(state: "hidden", review_note: "This fund closed in 2024.")

        get investors_path

        expect(my_suggestions.first["review"]).to include(
          "outcome" => "declined", "note" => "This fund closed in 2024."
        )
      end

      # Merged is a success: the member was right that the firm belonged here,
      # they just did not know it was already listed under another name.
      it "reports a merge as a success, naming the surviving entry" do
        mine.merge_into!(investor)

        get investors_path

        expect(my_suggestions.first["review"]).to include(
          "outcome" => "merged", "mergedInto" => "Cherry Ventures"
        )
      end

      # Otherwise the section becomes a permanent trophy shelf.
      it "drops a suggestion that has been live for a week" do
        mine.update!(state: "published")
        mine.update_column(:updated_at, 8.days.ago)

        get investors_path

        expect(my_suggestions).to be_empty
      end
    end

    it "does not let an ordinary member edit an entry" do
      get edit_investor_path(investor)

      expect(response).to have_http_status(:not_found)
    end
  end

  # Consent is not stored in the rating's state, so there is no write path that
  # can undo a withdrawal. A guard on "publish" would have to be repeated on
  # every action that sets the state, and the one that got forgotten would be a
  # silent republication without consent — which is exactly what happened before
  # these were written.
  describe "withdrawing consent" do
    let(:reader) { create(:person) }
    let!(:rating) { create(:investor_rating, investor: investor, author: member) }

    def visible_to_others?
      InvestorRatingPresenter.new(rating.reload, viewer: reader).as_json.present?
    end

    before do
      Consent.record!(person: member, purpose: "investor_ratings", granted: true)
      member.update!(investor_ratings_listed: true)
    end

    it "hides every rating in the same request" do
      expect { withdraw_rating_consent }.to change { visible_to_others? }.from(true).to(false)
    end

    it "leaves the author's own intent for the rating untouched" do
      withdraw_rating_consent

      expect(rating.reload.state).to eq("published")
    end

    it "does not let the author publish their way back without re-consenting" do
      withdraw_rating_consent

      patch investor_rating_path(investor, rating), params: { investor_rating: { state: "published" } }

      expect(visible_to_others?).to be(false)
    end

    it "does not let a moderator unhide their way back either" do
      withdraw_rating_consent
      moderator = create(:person).tap { |p| p.grant_role!("moderator") }
      sign_in_as(moderator)

      post admin_unhide_investor_rating_path(rating), params: { reason: "reviewed" }

      expect(visible_to_others?).to be(false)
    end

    it "keeps them out of the aggregate while consent is withdrawn" do
      2.times { create(:investor_rating, investor: investor, author: create(:person, :rates_investors)) }
      withdraw_rating_consent

      expect(InvestorPresenter.new(investor.reload, viewer: reader).as_json[:aggregate]).to be_nil
    end

    it "brings them back when consent is granted again" do
      withdraw_rating_consent

      expect { grant_rating_consent }.to change { visible_to_others? }.from(false).to(true)
    end

    # The symmetry has a limit, and it is the right one: turning the purpose
    # back on must not resurrect a rating the author had retired by hand.
    it "does not resurrect a rating the author withdrew themselves" do
      rating.update!(state: "withdrawn")
      withdraw_rating_consent
      grant_rating_consent

      expect(visible_to_others?).to be(false)
    end

    def withdraw_rating_consent
      patch settings_privacy_path, params: {
        consents: { directory_profile: "1", investor_ratings: "0" }
      }
    end

    def grant_rating_consent
      patch settings_privacy_path, params: {
        consents: { directory_profile: "1", investor_ratings: "1" }
      }
    end
  end
end
