require "rails_helper"

# The subject of a rating has no account here, cannot read what is written about
# it, and will usually hear about an entry second-hand if at all. Everything in
# this file exists because of that asymmetry: the report route is the only way a
# correction reaches anyone, and the audit log is the only place the decision is
# accountable.
RSpec.describe "Investor moderation", type: :request do
  let(:member) { create(:person) }
  let(:moderator) { create(:person).tap { |p| p.grant_role!("moderator") } }
  let(:investor) { create(:investor, name: "Cherry Ventures") }
  let!(:rating) do
    create(:investor_rating, investor: investor, author: create(:person, :rates_investors),
      body: "The partner we met went quiet for six weeks.")
  end

  describe "reporting" do
    before { sign_in_as(member) }

    it "accepts a report against a rating" do
      expect {
        post reports_path, params: {
          type: "InvestorRating", id: rating.id, reason: "inaccurate",
          details: "This names an individual."
        }
      }.to change(Report, :count).by(1)

      expect(Report.last.reportable).to eq(rating)
    end

    it "accepts a report against an investor entry" do
      post reports_path, params: { type: "Investor", id: investor.id, reason: "inaccurate",
        details: "This fund closed two years ago." }

      expect(Report.last.reportable).to eq(investor)
    end

    # Confirming that something was taken down is most of the disclosure and
    # none of the substance.
    it "404s a report against an already-hidden rating" do
      rating.update!(state: "hidden_by_moderator", moderation_note: "reviewed")

      post reports_path, params: { type: "InvestorRating", id: rating.id, reason: "abusive" }

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "the moderation queue" do
    it "is not reachable by an ordinary member" do
      sign_in_as(member)

      get admin_investors_path

      expect(response).to have_http_status(:not_found)
    end

    it "shows a moderator the ratings with an open report against them" do
      Report.create!(reportable: rating, reporter: member, reason: "inaccurate")
      sign_in_as(moderator)

      get admin_investors_path

      expect(response.body).to include("Cherry Ventures")
    end
  end

  describe "hiding a rating" do
    before { sign_in_as(moderator) }

    it "requires a reason, because the author is shown it" do
      post admin_hide_investor_rating_path(rating), params: { reason: "" }

      expect(rating.reload.state).to eq("published")
      expect(flash[:alert]).to match(/requires a reason/)
    end

    it "hides it and records the reason against the rating" do
      post admin_hide_investor_rating_path(rating), params: { reason: "Names an individual partner." }

      expect(rating.reload).to have_attributes(
        state: "hidden_by_moderator",
        moderation_note: "Names an individual partner."
      )
    end

    it "writes an immutable audit entry naming the actor and the reason" do
      expect {
        post admin_hide_investor_rating_path(rating), params: { reason: "Names an individual." }
      }.to change(AdminAuditEvent, :count).by(1)

      expect(AdminAuditEvent.newest_first.first).to have_attributes(
        action: AdminAuditEvent::HIDE_RATING,
        actor_name: moderator.full_name,
        target_label: "Rating of Cherry Ventures",
        reason: "Names an individual."
      )
    end

    it "restores it, and logs that too" do
      post admin_hide_investor_rating_path(rating), params: { reason: "reviewing" }
      post admin_unhide_investor_rating_path(rating), params: { reason: "no problem found" }

      expect(rating.reload).to have_attributes(state: "published", moderation_note: nil)
      expect(AdminAuditEvent.newest_first.first.action).to eq(AdminAuditEvent::UNHIDE_RATING)
    end

    it "takes a hidden rating out of the aggregate immediately" do
      2.times { create(:investor_rating, investor: investor, author: create(:person, :rates_investors)) }
      expect(InvestorPresenter.new(investor.reload, viewer: member).as_json[:aggregate]).to be_present

      post admin_hide_investor_rating_path(rating), params: { reason: "reviewed" }

      expect(InvestorPresenter.new(investor.reload, viewer: member).as_json[:aggregate]).to be_nil
    end
  end

  describe "publishing and merging" do
    before { sign_in_as(moderator) }

    # Before this existed a suggestion could only be published or merged, and
    # anything else sat in `proposed` indefinitely. Harmless while suggestions
    # were invisible; a queue with no exit once a member can watch their own.
    describe "declining a suggestion" do
      let!(:proposed) { create(:investor, :proposed, name: "Closed Fund", proposed_by: member) }

      it "requires a reason, because the proposer is shown it" do
        post decline_admin_investor_path(proposed), params: { reason: "" }

        expect(proposed.reload.state).to eq("proposed")
        expect(flash[:alert]).to match(/requires a reason/)
      end

      it "hides it and records why" do
        post decline_admin_investor_path(proposed), params: { reason: "This fund closed in 2024." }

        expect(proposed.reload).to have_attributes(
          state: "hidden", review_note: "This fund closed in 2024."
        )
        expect(proposed).to be_declined
      end

      it "logs it against the actor" do
        post decline_admin_investor_path(proposed), params: { reason: "Not an investor." }

        expect(AdminAuditEvent.newest_first.first).to have_attributes(
          action: AdminAuditEvent::DECLINE_INVESTOR,
          actor_name: moderator.full_name,
          target_label: "Closed Fund",
          reason: "Not an investor."
        )
      end

      it "keeps it out of the directory for everyone else" do
        post decline_admin_investor_path(proposed), params: { reason: "Not an investor." }
        sign_in_as(create(:person))

        get investor_path(proposed.slug)

        expect(response).to have_http_status(:not_found)
      end

      # A declined entry is hidden; a merged one is hidden too. They must not
      # report the same outcome to the member watching.
      it "is distinguishable from a merge" do
        merged = create(:investor, :proposed, proposed_by: member)
        merged.update!(state: "published")
        merged.merge_into!(investor)

        post decline_admin_investor_path(proposed), params: { reason: "Not an investor." }

        expect(proposed.reload).to be_declined
        expect(merged.reload).not_to be_declined
        expect(merged).to be_merged
      end
    end

    it "publishes a suggestion and logs it" do
      proposed = create(:investor, :proposed, name: "Suggested Fund")

      post publish_admin_investor_path(proposed), params: { reason: "checked the website" }

      expect(proposed.reload.state).to eq("published")
      expect(AdminAuditEvent.newest_first.first.action).to eq(AdminAuditEvent::PUBLISH_INVESTOR)
    end

    # Ratings move with a merge because they are about the firm, not about the
    # row somebody happened to type.
    it "carries ratings across when two entries for one firm are merged" do
      duplicate = create(:investor, name: "Cherry")
      create(:investor_rating, investor: duplicate, author: create(:person, :rates_investors))

      post merge_admin_investor_path(duplicate), params: { into_id: investor.id }

      expect(duplicate.reload).to have_attributes(state: "hidden", merged_into_id: investor.id)
      expect(investor.ratings.count).to eq(2)
    end

    # Both rows are one firm, so one member holding a rating on each would
    # become one member with two ratings of one firm — which the unique index
    # refuses, and which would double their weight in the average if it did not.
    context "when a member had rated both rows" do
      let(:author) { create(:person, :rates_investors) }
      let(:duplicate) { create(:investor, name: "Cherry") }
      let!(:superseded) { create(:investor_rating, investor: duplicate, author: author, overall: 1) }

      before { rating.update!(author: author) }

      it "keeps exactly one, the one the author can still reach" do
        post merge_admin_investor_path(duplicate), params: { into_id: investor.id }

        expect(investor.ratings.where(author: author).count).to eq(1)
        expect(investor.ratings.find_by(author: author)).to eq(rating)
      end

      # It used to be left behind on the hidden row: invisible on every page,
      # uneditable, and still listed in the author's Art. 15 export under a firm
      # name that no longer existed.
      it "does not strand the superseded copy where the author cannot manage it" do
        post merge_admin_investor_path(duplicate), params: { into_id: investor.id }

        expect(InvestorRating.exists?(superseded.id)).to be(false)
        expect(Privacy::Exporter.new(author).as_json[:investor_ratings].size).to eq(1)
      end

      it "records the deletion in the audit log, since it removed authored content" do
        post merge_admin_investor_path(duplicate), params: { into_id: investor.id }

        event = AdminAuditEvent.newest_first.first
        expect(event.action).to eq(AdminAuditEvent::MERGE_INVESTOR)
        expect(event.metadata["superseded_ratings"]).to eq(1)
      end

      it "tells the moderator it happened" do
        post merge_admin_investor_path(duplicate), params: { into_id: investor.id }

        expect(flash[:notice]).to match(/1 duplicate rating .* removed/)
      end
    end

    it "moves ratings across untouched when there is no overlap" do
      duplicate = create(:investor, name: "Cherry")
      theirs = create(:investor_rating, investor: duplicate, author: create(:person, :rates_investors))

      post merge_admin_investor_path(duplicate), params: { into_id: investor.id }

      expect(theirs.reload.investor_id).to eq(investor.id)
      expect(AdminAuditEvent.newest_first.first.metadata["superseded_ratings"]).to eq(0)
    end
  end
end
