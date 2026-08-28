module Search
  # One query, two result groups (P0-4).
  #
  # pg_search is deliberately not used. Its `against:` model does not fit two
  # viewer-dependent precomputed columns, and fighting it would cost more than
  # the SQL below. This way the visibility partitioning is explicit and testable.
  #
  # Facet semantics (AC 2): AND across facet types, OR within a facet type. So
  # "programme=se AND (skill=react OR skill=rust)" — a member matching either
  # skill qualifies, but they must also be on SE.
  class Query
    # word_similarity, not similarity. `similarity()` compares two whole
    # strings, so a one-character typo in a tag buried inside a long profile
    # document scores near zero and never matches. `word_similarity(query, doc)`
    # scores the query against the best-matching substring, which is what "typo
    # tolerant on names and tags" (AC 3) actually requires.
    #
    # 0.5 is empirical: high enough that unrelated words do not surface, low
    # enough to absorb an edit distance of one on a short token.
    TRIGRAM_THRESHOLD = 0.5
    DEFAULT_LIMIT = 40

    Result = Struct.new(:people, :projects, :people_count, :projects_count, :facets,
      :advice, keyword_init: true)

    def self.call(...) = new(...).call

    # `filters` is the parsed query string; see Search::Filters.
    def initialize(viewer:, filters: {}, limit: DEFAULT_LIMIT)
      @viewer = viewer
      @filters = Filters.new(filters)
      @limit = limit
    end

    def call
      people = people_scope
      projects = project_scope

      Result.new(
        people: people.limit(limit).to_a,
        projects: projects.limit(limit).to_a,
        people_count: people.limit(nil).count,
        projects_count: projects.limit(nil).count,
        facets: Facets.new(viewer: viewer, filters: filters).call,
        advice: advice_for(people, projects)
      )
    end

    private

    attr_reader :viewer, :filters, :limit

    # Which document column this viewer is allowed to search. An alumnus sees
    # alumni-only fields; a current student does not. There is no column
    # containing hidden fields, so they are unreachable by construction.
    def document_column
      viewer&.alumnus? ? "search_doc_alumni" : "search_doc_public"
    end

    def text_column
      viewer&.alumnus? ? "search_text_alumni" : "search_text_public"
    end

    def people_scope
      scope = Person.listed
        .includes(:city, :cohort, :tags)

      scope = apply_person_facets(scope)
      scope = apply_person_text(scope) if filters.query.present?
      scope = order_people(scope)
      scope
    end

    def apply_person_text(scope)
      scope
        .where(
          "#{document_column} @@ websearch_to_tsquery('simple', unaccent(:q)) " \
          "OR word_similarity(unaccent(:q), unaccent(#{text_column})) > :threshold",
          q: filters.query, threshold: TRIGRAM_THRESHOLD
        )
    end

    # AND across types, OR within. `where(column: array)` is already an IN,
    # which is the OR; chaining separate `where` calls gives the AND.
    def apply_person_facets(scope)
      scope = scope.where(programme: filters.programmes) if filters.programmes.any?
      scope = scope.where(status: filters.statuses) if filters.statuses.any?
      scope = scope.joins(:cohort).where(semesters: { id: cohort_ids }) if filters.cohorts.any?
      scope = scope.joins(:city).where(cities: { name: filters.cities }) if filters.cities.any?

      if filters.looking_for.any?
        scope = scope.where("looking_for && ARRAY[?]::varchar[]", filters.looking_for)
      end

      if filters.can_help_with.present?
        scope = scope.where("EXISTS (SELECT 1 FROM unnest(can_help_with) e WHERE e ILIKE ?)",
          "%#{Person.sanitize_sql_like(filters.can_help_with)}%")
      end

      # Every requested skill must be present (AND within a repeated facet is
      # wrong here — someone tagged react OR rust satisfies "either").
      if filters.skills.any?
        scope = scope.where(
          id: Tagging.where(taggable_type: "Person")
            .joins(:tag).where(tags: { slug: filters.skills })
            .select(:taggable_id)
        )
      end

      scope
    end

    def cohort_ids
      @cohort_ids ||= Semester.where(id: filters.cohorts).or(
        Semester.where(season: nil)
      ).pluck(:id).presence || Semester.none
    end

    # Ranking. Text relevance first when there is a query, then the two signals
    # the PRD asks for: a profile nobody has confirmed in 18 months is demoted
    # (P0-7 AC 3) and a profile with no headline ranks below one with.
    def order_people(scope)
      if filters.query.present?
        scope.order(
          Arel.sql(
            Person.sanitize_sql_array([
              "ts_rank(#{document_column}, websearch_to_tsquery('simple', unaccent(?))) DESC, " \
              "(freshness_confirmed_at IS NOT NULL AND freshness_confirmed_at > ?) DESC, " \
              "(headline IS NOT NULL) DESC, full_name ASC",
              filters.query, Person::STALE_AFTER.ago
            ])
          )
        )
      else
        scope.order(
          Arel.sql(
            Person.sanitize_sql_array([
              "(freshness_confirmed_at IS NOT NULL AND freshness_confirmed_at > ?) DESC, " \
              "(headline IS NOT NULL) DESC, updated_at DESC",
              Person::STALE_AFTER.ago
            ])
          )
        )
      end
    end

    def project_scope
      scope = Project.listed.includes(:tags, :start_semester, :end_semester, memberships: :person)

      # Record-level visibility (P0-3), enforced here rather than by
      # partitioning the index.
      scope = scope.where(visibility: "all_members") unless viewer&.alumnus?

      scope = scope.where(type_of: filters.project_types) if filters.project_types.any?
      scope = scope.where(status: filters.project_statuses) if filters.project_statuses.any?

      if filters.semesters.any?
        scope = scope.where(start_semester_id: filters.semesters)
          .or(scope.where(end_semester_id: filters.semesters))
      end

      tag_slugs = filters.tech + filters.domains
      if tag_slugs.any?
        scope = scope.where(
          id: Tagging.where(taggable_type: "Project")
            .joins(:tag).where(tags: { slug: tag_slugs })
            .select(:taggable_id)
        )
      end

      if filters.query.present?
        scope = scope.where(
          "search_doc @@ websearch_to_tsquery('simple', unaccent(:q)) " \
          "OR word_similarity(unaccent(:q), unaccent(search_text)) > :threshold",
          q: filters.query, threshold: TRIGRAM_THRESHOLD
        ).order(
          Arel.sql(
            Project.sanitize_sql_array([
              "ts_rank(search_doc, websearch_to_tsquery('simple', unaccent(?))) DESC, updated_at DESC",
              filters.query
            ])
          )
        )
      else
        scope = scope.order(updated_at: :desc)
      end

      scope
    end

    def advice_for(people, projects)
      return nil if people.limit(nil).exists? || projects.limit(nil).exists?

      ZeroResultAdvisor.new(viewer: viewer, filters: filters).call
    end
  end
end
