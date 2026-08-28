module Search
  # P0-4 AC 5: "Zero-result state suggests loosening the most restrictive active
  # filter by name, and offers the nearest-match tag."
  #
  # "Most restrictive" is computed rather than guessed: re-run the query with
  # each active facet dropped in turn, and name the one whose removal recovers
  # the most results. A guess ("probably the city") would often be wrong and
  # would send people down the wrong path.
  class ZeroResultAdvisor
    FACET_LABELS = {
      programmes: "programme",
      statuses: "status",
      cohorts: "cohort",
      cities: "city",
      skills: "skill",
      looking_for: "what they're looking for",
      project_types: "project type",
      project_statuses: "project status",
      semesters: "semester",
      tech: "technology",
      domains: "domain"
    }.freeze

    Advice = Struct.new(:loosen_facet, :loosen_label, :recovered_count, :nearest_tags,
      keyword_init: true)

    def initialize(viewer:, filters:)
      @viewer = viewer
      @filters = filters
    end

    def call
      Advice.new(
        loosen_facet: best_drop&.first,
        loosen_label: best_drop && FACET_LABELS[best_drop.first],
        recovered_count: best_drop&.last,
        nearest_tags: nearest_tags
      )
    end

    private

    attr_reader :viewer, :filters

    # [facet, recovered_count] for the single facet whose removal helps most,
    # or nil when dropping any one of them still returns nothing.
    def best_drop
      return @best_drop if defined?(@best_drop)

      candidates = filters.active_facets.filter_map do |facet|
        count = count_without(facet)
        [ facet, count ] if count.positive?
      end

      @best_drop = candidates.max_by(&:last)
    end

    def count_without(facet)
      result = Query.new(viewer: viewer, filters: filters.without(facet).to_params, limit: 1).call
      result.people_count + result.projects_count
    rescue StandardError
      0
    end

    # The other half of the advice: the query looked like a tag but matched
    # nothing, so offer the closest tags we do have. Trigram similarity, which
    # is the same mechanism that makes the main search typo-tolerant.
    def nearest_tags
      return [] if filters.query.blank?

      Tag.canonical
        .where("similarity(slug, ?) > 0.25", filters.query)
        .order(Arel.sql(Tag.sanitize_sql_array([ "similarity(slug, ?) DESC", filters.query ])))
        .limit(3)
        .map { |tag| { slug: tag.slug, label: tag.label, kind: tag.kind } }
    end
  end
end
