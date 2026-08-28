# The chokepoint for investors, mirroring PersonPresenter and ProjectPresenter.
# Nothing else in the application may serialise an Investor.
#
# THE THRESHOLD IS THE POINT OF THIS FILE.
#
# An average is only computed once there are MIN_RATINGS_FOR_AGGREGATE published
# ratings. Below that the individual ratings still render — they are attributed
# and self-evidently one person's account of one meeting — but no score,
# average or star count is computed, and none is sent to the client.
#
# The reasoning: CODE had roughly 457 enrolled students. An average over one
# rating is one person's opinion wearing the authority of a number, and it is
# the exact form in which a grudge does the most damage to a firm that has no
# account here and no way to reply. Three is not a magic number; it is the
# smallest one at which a reader can see disagreement.
class InvestorPresenter
  MIN_RATINGS_FOR_AGGREGATE = 3

  def initialize(investor, viewer:, ratings: nil)
    @investor = investor
    @viewer = viewer
    @loaded_ratings = ratings
  end

  def as_json(*)
    return nil if viewer.nil?

    # The proposer sees their own suggestion at every stage. Without this it
    # disappeared the moment they submitted it — no way to tell whether it had
    # been published, refused, or forgotten. Everyone else still sees only what
    # a moderator has published.
    return nil unless investor.state_published? || viewer.moderator? || own_proposal?

    {
      id: investor.id,
      slug: investor.slug,
      name: investor.name,
      kind: investor.kind,
      kindLabel: investor.kind_label,
      rateable: investor.rateable?,
      oneLiner: investor.one_liner.presence,
      description: investor.description.presence,
      website: investor.website.presence,
      hq: hq_payload,
      stages: investor.stages.presence,
      stageLabels: investor.stage_labels.presence,
      chequeRange: investor.cheque_range_label,
      sectors: sector_payload,
      curated: investor.curated,
      ratingCount: visible_ratings.size,
      aggregate: aggregate,
      state: investor.state,
      review: review_payload
    }.compact
  end

  # The reason an aggregate is withheld, so the page can say so rather than
  # rendering a conspicuous blank. "Not enough accounts yet" is information; an
  # empty box is a bug report.
  def aggregate_withheld?
    visible_ratings.size.positive? && visible_ratings.size < MIN_RATINGS_FOR_AGGREGATE
  end

  private

  attr_reader :investor, :viewer

  def own_proposal? = investor.proposed_by?(viewer)

  # Only for the person who suggested it. Moderators have their own queue, and
  # attaching this to every published investor they open would be noise.
  #
  # The outcome is spelled out rather than left to be inferred from `state`,
  # because `hidden` means two opposite things: merged is a success — the firm
  # IS in the list, under the surviving name — and declined is not.
  def review_payload
    return nil unless own_proposal?

    outcome =
      if investor.merged? then "merged"
      elsif investor.declined? then "declined"
      elsif investor.state_proposed? then "pending"
      else "published"
      end

    {
      outcome: outcome,
      note: investor.review_note.presence,
      mergedInto: investor.merged? ? investor.canonical.name : nil
    }.compact
  end

  def visible_ratings
    @visible_ratings ||= @loaded_ratings&.select(&:visible_to_members?) ||
      investor.visible_ratings.to_a
  end

  # Nil below the threshold. Not zero, not a partial average with a caveat
  # attached — absent, so there is nothing for a screenshot to misrepresent.
  def aggregate
    return nil if visible_ratings.size < MIN_RATINGS_FOR_AGGREGATE

    {
      count: visible_ratings.size,
      overall: mean_of("overall"),
      axes: InvestorRating::OPTIONAL_AXES.filter_map { |axis| axis_payload(axis) }.presence,
      wouldWorkWithAgain: would_work_with_again_payload
    }.compact
  end

  def axis_payload(axis)
    mean = mean_of(axis)
    return nil if mean.nil?

    {
      axis: axis,
      label: InvestorRating::AXIS_LABELS.fetch(axis),
      value: mean,
      count: visible_ratings.count { |rating| rating.public_send(axis).present? }
    }
  end

  # Each optional axis carries its own threshold. Three ratings overall does not
  # license publishing an average of the one person who happened to score
  # "fairness of terms" — that is the single-rating problem again, wearing the
  # aggregate's clothes.
  def mean_of(axis)
    values = visible_ratings.filter_map { |rating| rating.public_send(axis) }
    return nil if values.size < MIN_RATINGS_FOR_AGGREGATE

    (values.sum.to_f / values.size).round(1)
  end

  def would_work_with_again_payload
    answered = visible_ratings.reject { |rating| rating.would_work_with_again.nil? }
    return nil if answered.size < MIN_RATINGS_FOR_AGGREGATE

    { yes: answered.count(&:would_work_with_again), of: answered.size }
  end

  def hq_payload
    return { country: investor.country } if investor.hq_city.nil? && investor.country.present?
    return nil if investor.hq_city.nil?

    { city: investor.hq_city.name, country: investor.hq_city.country }
  end

  def sector_payload
    investor.sector_tags.map { |tag| { slug: tag.slug, label: tag.label } }.presence
  end
end
