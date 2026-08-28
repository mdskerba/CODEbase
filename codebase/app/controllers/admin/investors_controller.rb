module Admin
  # The moderation surface for the investor database.
  #
  # A firm has no account here. It cannot see what is written about it, cannot
  # reply, and will usually only hear about an entry second-hand. That asymmetry
  # is the reason this controller exists and the reason every action in it
  # writes an AdminAuditEvent: the accountability has to sit somewhere, and it
  # cannot sit with the subject.
  class InvestorsController < ApplicationController
    before_action :require_moderator

    def index
      render inertia: "Admin/Investors", props: {
        proposed: Investor.where(state: "proposed").order(:created_at).map { |i| investor_payload(i) },
        published: Investor.listed.order(:name).limit(200).map { |i| investor_payload(i) },
        hiddenRatings: hidden_rating_payload,
        reportedRatings: reported_rating_payload,
        lists: list_payload
      }
    end

    def publish
      investor = Investor.find(params[:id])
      investor.update!(state: "published")

      AdminAuditEvent.record!(action: AdminAuditEvent::PUBLISH_INVESTOR,
        actor: current_person, target: investor, reason: params[:reason])

      redirect_to admin_investors_path, notice: "#{investor.name} published."
    end

    # A reason is required, and the member who suggested it is shown it.
    #
    # Before this existed, a suggestion could only be published or merged —
    # anything else sat in `proposed` forever. That was invisible while
    # suggestions were invisible; now that a member can watch their own, a queue
    # with no exit would be the more conspicuous failure.
    def decline
      investor = Investor.find(params[:id])

      if params[:reason].blank?
        return redirect_to admin_investors_path, alert: "Declining a suggestion requires a reason."
      end

      investor.update!(state: "hidden", review_note: params[:reason])

      AdminAuditEvent.record!(action: AdminAuditEvent::DECLINE_INVESTOR,
        actor: current_person, target: investor, reason: params[:reason])

      redirect_to admin_investors_path,
        notice: "#{investor.name} declined. Whoever suggested it can see why."
    end

    # Merging keeps the list from fragmenting into "Cherry Ventures", "Cherry"
    # and "cherry ventures gmbh" — the same rot Tag#merged_into exists for, and
    # the reason ratings move with the merge: they are about the firm, not about
    # the row somebody happened to type.
    def merge
      investor = Investor.find(params[:id])
      target = Investor.find(params[:into_id])

      superseded = investor.merge_into!(target)

      # The count goes in the log because the merge deleted member-authored
      # content. Rare, but it is exactly the kind of thing that should not be
      # discoverable only by its absence.
      AdminAuditEvent.record!(action: AdminAuditEvent::MERGE_INVESTOR,
        actor: current_person, target: investor, reason: params[:reason],
        merged_into: target.name, superseded_ratings: superseded)

      notice = "#{investor.name} merged into #{target.name}."
      if superseded.positive?
        notice += " #{superseded} duplicate #{'rating'.pluralize(superseded)} " \
                  "by members who had rated both were removed."
      end

      redirect_to admin_investors_path, notice: notice
    rescue ArgumentError => e
      redirect_to admin_investors_path, alert: e.message
    end

    # A reason is required, not optional. A takedown with no stated ground is
    # indistinguishable from a moderator disliking the entry, and the author is
    # shown this text — they are the only person positioned to correct it.
    def hide_rating
      rating = InvestorRating.find(params[:id])

      if params[:reason].blank?
        return redirect_to admin_investors_path, alert: "Hiding a rating requires a reason."
      end

      rating.update!(state: "hidden_by_moderator", moderation_note: params[:reason])

      AdminAuditEvent.record!(action: AdminAuditEvent::HIDE_RATING,
        actor: current_person, target: rating, reason: params[:reason])

      redirect_to admin_investors_path, notice: "Rating hidden. The author can see why."
    end

    def unhide_rating
      rating = InvestorRating.find(params[:id])
      rating.update!(state: "published", moderation_note: nil)

      AdminAuditEvent.record!(action: AdminAuditEvent::UNHIDE_RATING,
        actor: current_person, target: rating, reason: params[:reason])

      redirect_to admin_investors_path, notice: "Rating restored."
    end

    private

    def require_moderator
      return if current_person&.moderator?

      render inertia: "Errors/NotFound", props: {}, status: :not_found
    end

    def investor_payload(investor)
      {
        id: investor.id,
        slug: investor.slug,
        name: investor.name,
        kind: investor.kind,
        kindLabel: investor.kind_label,
        rateable: investor.rateable?,
        oneLiner: investor.one_liner,
        website: investor.website,
        curated: investor.curated,
        state: investor.state,
        proposedBy: investor.proposed_by&.full_name,
        ratingCount: investor.ratings.published.count
      }
    end

    def list_payload
      InvestorList.includes(entries: :investor).order(:title).map do |list|
        {
          id: list.id,
          title: list.title,
          slug: list.slug,
          description: list.description,
          state: list.state,
          entries: list.entries.map do |entry|
            { investorId: entry.investor_id, name: entry.investor.name, note: entry.note }
          end
        }
      end
    end

    def hidden_rating_payload
      InvestorRating.where(state: "hidden_by_moderator").includes(:investor, :author)
        .order(updated_at: :desc).limit(50).map { |rating| rating_payload(rating) }
    end

    # Ratings with an open report against them — the queue a moderator actually
    # works from. Reports themselves stay in Admin::ReportsController; this is
    # the same rows, joined to the thing they are about.
    def reported_rating_payload
      ids = Report.open_reports.where(reportable_type: "InvestorRating").pluck(:reportable_id)

      InvestorRating.visible.where(id: ids).includes(:investor, :author)
        .map { |rating| rating_payload(rating) }
    end

    def rating_payload(rating)
      {
        id: rating.id,
        investor: rating.investor.name,
        investorSlug: rating.investor.slug,
        author: rating.author&.full_name,
        interactionLabel: rating.interaction_label,
        interactionPeriod: rating.interaction_period,
        overall: rating.overall,
        body: rating.body,
        state: rating.state,
        moderationNote: rating.moderation_note
      }
    end
  end
end
