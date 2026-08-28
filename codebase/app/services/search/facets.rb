module Search
  # The facet lists shown alongside results, with counts.
  #
  # Counts are computed over the listed population rather than over the current
  # result set, so a facet never silently disappears once you have narrowed to
  # nothing — which would leave the member with no way back.
  class Facets
    def initialize(viewer:, filters:)
      @viewer = viewer
      @filters = filters
    end

    def call
      {
        programmes: programme_facet,
        statuses: status_facet,
        cohorts: cohort_facet,
        cities: city_facet,
        skills: tag_facet("Person", %w[skill tech]),
        lookingFor: looking_for_facet,
        projectTypes: project_type_facet,
        projectStatuses: project_status_facet,
        tech: tag_facet("Project", %w[tech]),
        domains: tag_facet("Project", %w[domain])
      }
    end

    private

    attr_reader :viewer, :filters

    def base_people = Person.listed

    def base_projects
      scope = Project.listed
      scope = scope.where(visibility: "all_members") unless viewer&.alumnus?
      scope
    end

    def programme_facet
      counts = base_people.where.not(programme: nil).group(:programme).count

      Person::PROGRAMMES.filter_map do |code|
        next if counts[code].to_i.zero?

        { value: code, label: programme_label(code), count: counts[code] }
      end
    end

    def status_facet
      # A member who has hidden their status must not be counted into a bucket
      # that would then reveal it by elimination.
      counts = base_people.where(status_hidden: false).group(:status).count

      Person::STATUSES.filter_map do |status|
        next if counts[status].to_i.zero?

        { value: status, label: status.capitalize, count: counts[status] }
      end
    end

    def cohort_facet
      counts = base_people.where.not(cohort_id: nil).group(:cohort_id).count
      return [] if counts.empty?

      Semester.where(id: counts.keys).chronological.reverse.map do |semester|
        { value: semester.id, label: semester.code, count: counts[semester.id] }
      end
    end

    def city_facet
      base_people.joins(:city).group("cities.name").order(Arel.sql("COUNT(*) DESC")).limit(20)
        .count.map { |name, count| { value: name, label: name, count: count } }
    end

    def looking_for_facet
      counts = Hash.new(0)
      base_people.where.not(looking_for: []).pluck(:looking_for).each do |values|
        values.each { |value| counts[value] += 1 }
      end

      Person::LOOKING_FOR_OPTIONS.filter_map do |option|
        next if counts[option].zero?

        { value: option, label: Person::LOOKING_FOR_LABELS[option], count: counts[option] }
      end
    end

    def project_type_facet
      counts = base_projects.group(:type_of).count

      Project::TYPES.filter_map do |type|
        next if counts[type].to_i.zero?

        { value: type, label: ProjectPresenter::TYPE_LABELS.fetch(type, type), count: counts[type] }
      end
    end

    def project_status_facet
      counts = base_projects.group(:status).count

      Project::STATUSES.filter_map do |status|
        next if counts[status].to_i.zero?

        { value: status, label: status.capitalize, count: counts[status] }
      end
    end

    def tag_facet(taggable_type, kinds)
      ids = taggable_type == "Person" ? base_people.select(:id) : base_projects.select(:id)

      Tag.joins(:taggings)
        .where(kind: kinds, taggings: { taggable_type: taggable_type, taggable_id: ids })
        .group("tags.id", "tags.slug", "tags.label")
        .order(Arel.sql("COUNT(taggings.id) DESC"))
        .limit(25)
        .count
        .map { |(_id, slug, label), count| { value: slug, label: label, count: count } }
    end

    def programme_label(code)
      {
        "se" => "Software Engineering",
        "ddi" => "Digital Design & Innovation",
        "bme" => "Business & Marketing Engineering",
        "msc_tm" => "MSc Technology & Management"
      }.fetch(code, code)
    end
  end
end
