# The investor database.
#
# Deliberately NOT folded into Search::Query alongside people and projects. That
# query is partitioned by viewer visibility because a person's fields are; an
# investor is a firm with no per-viewer visibility at all, so mixing the two
# would drag Facets, ZeroResultAdvisor and the performance gate into a problem
# none of them have. This is its own index, with its own filters.
class InvestorsController < ApplicationController
  before_action :load_investor, only: %i[show edit update]
  before_action :require_moderator, only: %i[edit update]

  DEFAULT_LIMIT = 60
  TRIGRAM_THRESHOLD = Search::Query::TRIGRAM_THRESHOLD

  def index
    investors = filtered_scope
      .includes(:tags, :hq_city)
      .limit(DEFAULT_LIMIT)
      .to_a

    # One query for every rating in the page rather than one per investor.
    # InvestorPresenter takes them pre-loaded so the threshold arithmetic does
    # not turn an index page into sixty COUNT(*)s.
    ratings = InvestorRating.visible.where(investor: investors).group_by(&:investor_id)

    render inertia: "Investors/Index", props: {
      filters: filter_params,
      investors: investors.filter_map do |investor|
        InvestorPresenter.new(investor, viewer: current_person,
          ratings: ratings.fetch(investor.id, [])).as_json
      end,
      count: filtered_scope.limit(nil).count,
      lists: list_payload,
      options: filter_options,
      mySuggestions: my_suggestions_payload,
      facetSuggestion: facet_suggestion,
      minimumForAggregate: InvestorPresenter::MIN_RATINGS_FOR_AGGREGATE
    }
  end

  def show
    return render_not_found if @investor.nil?

    ratings = @investor.ratings.includes(:author, :project).newest_first.to_a

    render inertia: "Investors/Show", props: {
      investor: InvestorPresenter.new(@investor, viewer: current_person, ratings: ratings).as_json,
      aggregateWithheld: presenter_for(@investor, ratings).aggregate_withheld?,
      minimumForAggregate: InvestorPresenter::MIN_RATINGS_FOR_AGGREGATE,
      ratings: ratings.filter_map { |r| InvestorRatingPresenter.new(r, viewer: current_person).as_json },
      ownRating: own_rating_payload(ratings),
      canRate: @investor.rateable?,
      hasRatingConsent: Consent.granted?(current_person, "investor_ratings"),
      ratingOptions: rating_options
    }
  end

  def new
    render inertia: "Investors/New", props: { options: form_options }
  end

  # Members propose; moderators publish. An open write path to a shared
  # reference list is how it fills with duplicates and half-remembered names —
  # the same problem Tag solves with a curated seed plus merging.
  def create
    investor = Investor.new(investor_params.except(:sector_tags))
    investor.proposed_by = current_person
    investor.state = "proposed"
    investor.curated = false

    if investor.save
      apply_tags(investor)
      redirect_to investors_path,
        notice: "Thank you — #{investor.name} has been sent to the directory administrator to publish."
    else
      redirect_to new_investor_path, inertia: { errors: investor.errors.to_hash(true) }
    end
  end

  def edit
    return render_not_found if @investor.nil?

    render inertia: "Investors/Edit", props: {
      investor: InvestorPresenter.new(@investor, viewer: current_person).as_json,
      form: {
        name: @investor.name,
        kind: @investor.kind,
        oneLiner: @investor.one_liner,
        description: @investor.description,
        website: @investor.website,
        hqCityId: @investor.hq_city_id,
        country: @investor.country,
        stages: @investor.stages,
        chequeMinEur: @investor.cheque_min_eur,
        chequeMaxEur: @investor.cheque_max_eur,
        sectorTags: @investor.sector_tags.map(&:label)
      },
      options: form_options
    }
  end

  def update
    if @investor.update(investor_params.except(:sector_tags))
      apply_tags(@investor)
      redirect_to investor_path(@investor), notice: "Investor updated."
    else
      redirect_to edit_investor_path(@investor), inertia: { errors: @investor.errors.to_hash(true) }
    end
  end

  private

  def load_investor
    # Found by slug or id, and followed through a merge — a bookmarked URL for a
    # firm that has since been merged should land on the surviving entry rather
    # than 404.
    found = Investor.find_by(slug: params[:id]) || Investor.find_by(id: params[:id])

    # A member following the link to their own suggestion has to land on THAT
    # row, not on whatever it was merged into — otherwise a declined or pending
    # entry silently becomes somebody else's published one.
    @investor = found&.proposed_by?(current_person) ? found : found&.canonical

    return if @investor.nil?
    return if @investor.state_published? || current_person&.moderator?
    return if @investor.proposed_by?(current_person)

    @investor = nil
  end

  def presenter_for(investor, ratings)
    InvestorPresenter.new(investor, viewer: current_person, ratings: ratings)
  end

  def require_moderator
    return if current_person&.moderator?

    render_not_found
  end

  def render_not_found
    render inertia: "Errors/NotFound", props: {}, status: :not_found
  end

  def filtered_scope
    scope = Investor.listed

    scope = scope.where(kind: filter_params[:kinds]) if filter_params[:kinds].any?
    scope = scope.where(country: filter_params[:countries]) if filter_params[:countries].any?

    if filter_params[:stages].any?
      scope = scope.where("stages && ARRAY[?]::varchar[]", filter_params[:stages])
    end

    if filter_params[:sectors].any?
      scope = scope.where(
        id: Tagging.where(taggable_type: "Investor")
          .joins(:tag).where(tags: { slug: filter_params[:sectors] })
          .select(:taggable_id)
      )
    end

    if filter_params[:list].present?
      scope = scope.where(
        id: InvestorListEntry.joins(:investor_list)
          .where(investor_lists: { slug: filter_params[:list], state: "published" })
          .select(:investor_id)
      )
    end

    # "Writes a cheque this size" means the range overlaps, not that the minimum
    # is below it. A fund writing €500k–2m is a match for a founder raising
    # €1m even though its floor is not.
    if filter_params[:cheque].present?
      scope = scope.where(
        "(cheque_min_eur IS NULL OR cheque_min_eur <= :amount) AND " \
        "(cheque_max_eur IS NULL OR cheque_max_eur >= :amount)",
        amount: filter_params[:cheque]
      )
    end

    scope = apply_text(scope) if filter_params[:q].present?
    order(scope)
  end

  # The same two-pronged match the rest of the app uses: a websearch tsquery for
  # real terms, plus a trigram fallback so "Cheery Ventures" still finds Cherry.
  def apply_text(scope)
    scope.where(
      "search_doc @@ websearch_to_tsquery('simple', unaccent(:q)) " \
      "OR word_similarity(unaccent(:q), unaccent(search_text)) > :threshold",
      q: filter_params[:q], threshold: TRIGRAM_THRESHOLD
    )
  end

  # Curated entries first when there is nothing to rank by. A member browsing
  # cold should meet the vetted list, not whichever proposal was published last.
  def order(scope)
    if filter_params[:q].present?
      scope.order(
        Arel.sql(
          Investor.sanitize_sql_array([
            "ts_rank(search_doc, websearch_to_tsquery('simple', unaccent(?))) DESC, name ASC",
            filter_params[:q]
          ])
        )
      )
    else
      scope.order(Arel.sql("curated DESC, name ASC"))
    end
  end

  def filter_params
    @filter_params ||= {
      q: params[:q].presence,
      kinds: Array(params[:kind]).map(&:to_s) & Investor::KINDS,
      stages: Array(params[:stage]).map(&:to_s) & Investor::STAGES,
      sectors: Array(params[:sector]).map(&:to_s).compact_blank,
      countries: Array(params[:country]).map(&:to_s).compact_blank,
      cheque: params[:cheque].presence&.to_i,
      list: params[:list].presence
    }
  end

  # Kept OUT of the main result list on purpose. A pending entry mixed in with
  # published ones would read as published to the person who suggested it, which
  # is the opposite of what they need to know. It gets its own small section,
  # and only its proposer ever sees it.
  #
  # Published suggestions drop off once they have been live for a week: by then
  # the answer has been delivered and the section should go quiet rather than
  # accumulate a permanent trophy shelf.
  def my_suggestions_payload
    scope = Investor.where(proposed_by: current_person)
      .where("state <> 'published' OR updated_at > ?", 7.days.ago)
      .order(created_at: :desc)
      .limit(10)

    scope.filter_map { |investor| InvestorPresenter.new(investor, viewer: current_person).as_json }
  end

  # Kind and stage are no longer in the search document, because a term that
  # matched two thirds of the corpus could not rank anything — see
  # Search::DocumentBuilder#build_investor.
  #
  # The cost of that is real, though: somebody who types "accelerator" now gets
  # only the firms with the word in their name, when the Type filter would give
  # them the whole set. So when a query looks like a filter value, say so and
  # offer the filter. This is the same instinct as Search::ZeroResultAdvisor on
  # the directory — meet the member where they typed, rather than expecting them
  # to have noticed the rail.
  def facet_suggestion
    query = filter_params[:q].to_s.downcase.strip
    return nil if query.blank?

    candidates =
      Investor::KIND_LABELS.reject { |value, _| filter_params[:kinds].include?(value) }
        .map { |value, label| [ "kind", value, label ] } +
      Investor::STAGE_LABELS.reject { |value, _| filter_params[:stages].include?(value) }
        .map { |value, label| [ "stage", value, label ] }

    # Whole-label matches first. "seed" has to mean Seed rather than Pre-seed,
    # and a word-level pass alone would hand back whichever happened to be
    # declared first.
    found = candidates.find { |_, _, label| normalise(label) == normalise(query) } ||
      candidates.find { |_, _, label| normalise(label).split.any? { |word| word == normalise(query) } }

    return nil if found.nil?

    param, value, label = found
    { param: param, value: value, label: label, count: matching_count(param, value) }
  end

  # Lower-cased, separators flattened and de-pluralised, so "Accelerator",
  # "accelerators" and "pre-seed" all land — while "seedcamp" does not, because
  # this compares whole words rather than substrings.
  def normalise(text)
    text.to_s.downcase.gsub(/[\s\-]+/, " ").strip.sub(/s\z/, "")
  end

  def matching_count(param, value)
    return Investor.listed.where(kind: value).count if param == "kind"

    Investor.listed.where("stages && ARRAY[?]::varchar[]", [ value ]).count
  end

  def filter_options
    {
      kinds: Investor::KINDS.map { |k| { value: k, label: Investor::KIND_LABELS.fetch(k, k) } },
      stages: Investor::STAGES.map { |s| { value: s, label: Investor::STAGE_LABELS.fetch(s, s) } },
      countries: Investor.listed.where.not(country: nil).distinct.order(:country).pluck(:country),
      sectors: Tag.joins(:taggings).where(taggings: { taggable_type: "Investor" })
        .distinct.order(:label).pluck(:slug, :label).map { |slug, label| { value: slug, label: label } }
    }
  end

  def form_options
    {
      kinds: Investor::KINDS.map { |k| { value: k, label: Investor::KIND_LABELS.fetch(k, k) } },
      rateableKinds: Investor::RATEABLE_KINDS,
      stages: Investor::STAGES.map { |s| { value: s, label: Investor::STAGE_LABELS.fetch(s, s) } },
      cities: City.order(:name).limit(500).map { |c| { value: c.id, label: "#{c.name}, #{c.country}" } },
      curatedSectors: Tag.curated.canonical.where(kind: "domain").order(:label).pluck(:label)
    }
  end

  def rating_options
    {
      interactionKinds: InvestorRating::INTERACTION_KINDS.map do |kind|
        { value: kind, label: InvestorRating::INTERACTION_LABELS.fetch(kind) }
      end,
      axes: InvestorRating::OPTIONAL_AXES.map do |axis|
        { value: axis, label: InvestorRating::AXIS_LABELS.fetch(axis) }
      end,
      projects: current_person.projects.order(:title).map { |p| { value: p.id, label: p.title } },
      maxBody: InvestorRating::MAX_BODY
    }
  end

  def own_rating_payload(ratings)
    own = ratings.find { |rating| rating.author_id == current_person.id }
    return nil if own.nil?

    InvestorRatingPresenter.new(own, viewer: current_person).as_json
  end

  def list_payload
    InvestorList.listed.includes(:entries).order(:title).map do |list|
      { id: list.id, slug: list.slug, title: list.title,
        description: list.description, count: list.entries.size }
    end
  end

  def apply_tags(investor)
    desired = Array(params.dig(:investor, :sector_tags))
      .filter_map { |label| Tag.normalize_and_find_or_create(label, kind: "domain") }
      .uniq

    investor.taggings.where.not(tag_id: desired.map(&:id)).destroy_all
    desired.each { |tag| investor.taggings.find_or_create_by!(tag: tag) }
  end

  def investor_params
    params.expect(investor: [
      :name, :kind, :one_liner, :description, :website,
      :hq_city_id, :country, :cheque_min_eur, :cheque_max_eur,
      { stages: [], sector_tags: [] }
    ])
  end
end
