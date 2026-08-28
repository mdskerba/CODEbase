module Search
  # Parses the query string into facets, and serialises them back.
  #
  # P0-4 AC 4: "Active filters are reflected in the URL so a result set can be
  # shared or bookmarked." Keeping the round trip in one class is what makes
  # that true rather than approximately true — a filter the parser accepts but
  # the serialiser drops produces a link that does not reproduce what the
  # sender was looking at.
  class Filters
    ARRAY_FACETS = %i[
      programmes statuses cohorts cities skills looking_for
      project_types project_statuses semesters tech domains
    ].freeze

    SCALAR_FACETS = %i[query can_help_with].freeze

    attr_reader(*ARRAY_FACETS, *SCALAR_FACETS)

    def initialize(params = {})
      params = params.to_unsafe_h if params.respond_to?(:to_unsafe_h)
      params = params.symbolize_keys

      @query = params[:q].to_s.strip.presence
      @can_help_with = params[:can_help_with].to_s.strip.presence

      ARRAY_FACETS.each do |facet|
        instance_variable_set("@#{facet}", normalize_array(params[facet]))
      end
    end

    def any?
      query.present? || can_help_with.present? ||
        ARRAY_FACETS.any? { |facet| public_send(facet).any? }
    end

    def active_facets
      ARRAY_FACETS.select { |facet| public_send(facet).any? }
    end

    # The number of distinct facet types in play, used by the zero-result
    # advisor to decide whether loosening is even possible.
    def facet_count = active_facets.size

    def to_params
      params = {}
      params[:q] = query if query.present?
      params[:can_help_with] = can_help_with if can_help_with.present?

      ARRAY_FACETS.each do |facet|
        values = public_send(facet)
        params[facet] = values if values.any?
      end

      params
    end

    # A copy with one facet removed — the advisor's "what if we dropped this?"
    def without(facet)
      self.class.new(to_params.except(facet.to_sym))
    end

    private

    def normalize_array(value)
      Array(value).flat_map { |entry| entry.to_s.split(",") }
        .map(&:strip).reject(&:blank?).uniq
    end
  end
end
