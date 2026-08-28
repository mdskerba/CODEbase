# The chokepoint for a single rating.
#
# A withdrawn or moderator-hidden rating is ABSENT rather than blanked, for the
# same reason PersonPresenter omits hidden fields instead of nulling them: an
# entry that renders as "[removed]" tells every reader that something was said
# and taken down, which is most of the disclosure and none of the substance.
#
# The one exception is the author, who sees their own withdrawn rating — they
# need to be able to find it in order to restore or edit it.
class InvestorRatingPresenter
  def initialize(rating, viewer:)
    @rating = rating
    @viewer = viewer
  end

  def as_json(*)
    return nil if viewer.nil?
    return nil unless visible?

    {
      id: rating.id,
      investorId: rating.investor_id,
      author: author_payload,
      interactionKind: rating.interaction_kind,
      interactionLabel: rating.interaction_label,
      # Month and year. See InvestorRating#interaction_period.
      interactionPeriod: rating.interaction_period,
      # The same fact in the form the edit form's <input type="month"> needs.
      # Without it the form cannot prefill the date, and since submit is gated
      # on the date being present, the author could not save an edit at all
      # without retyping it.
      interactionMonth: rating.interaction_at&.strftime("%Y-%m"),
      project: project_payload,
      scores: rating.axis_scores,
      overall: rating.overall,
      wouldWorkWithAgain: rating.would_work_with_again,
      body: rating.body.presence,
      state: rating.state,
      isOwn: own?,
      canEdit: rating.editable_by?(viewer),
      moderationNote: moderator_note
    }.compact
  end

  private

  attr_reader :rating, :viewer

  def own? = rating.author_id == viewer.id

  def visible?
    return true if rating.visible_to_members?
    return true if own? && !rating.state_hidden_by_moderator?

    viewer.moderator?
  end

  # Ratings are attributed — that is the deal, and it is what keeps them
  # civil. The author is serialised through the same fields PersonCard already
  # uses, not through PersonPresenter: a rating list must not become a second
  # route to a profile's visibility-controlled fields.
  def author_payload
    return { name: "Former member", anonymised: true } if rating.author.nil?

    {
      id: rating.author_id,
      name: rating.author.full_name,
      cohort: rating.author.cohort&.code,
      anonymised: false
    }.compact
  end

  def project_payload
    return nil if rating.project.nil?
    return nil unless rating.project.visible_to?(viewer)

    { id: rating.project_id, title: rating.project.title }
  end

  # Why an entry was hidden is shown to moderators and to the author. Telling
  # the author is the point: a takedown they cannot see the reason for is
  # indistinguishable from a bug, and they are the person who would correct it.
  def moderator_note
    return nil unless viewer.moderator? || own?

    rating.moderation_note.presence
  end
end
