module Metrics
  # §7's leading indicators (weeks 1-8), with the PRD's own targets alongside so
  # a reading is interpretable without going back to the document.
  #
  # Every target here is explicitly a hypothesis. The PRD: "Baseline for all
  # targets: none exists. First measurement period sets the baseline; targets
  # below are hypotheses, and being wrong about them is informative rather than
  # a failure."
  class Leading
    Metric = Struct.new(:key, :label, :value, :unit, :target, :stretch, :note, keyword_init: true)

    def initialize(window: 60.days, eligible_students: nil)
      @window = window
      @since = window.ago
      # There is no enrolment feed while OQ-3 is open, so the denominator for
      # "profile creation among eligible current students" has to be supplied.
      @eligible_students = eligible_students
    end

    def call
      [
        profile_creation,
        profile_completeness,
        weekly_search_sessions,
        contact_relay_rate,
        current_semester_projects,
        zero_result_rate,
        investor_coverage
      ]
    end

    private

    attr_reader :window, :since, :eligible_students

    def profile_creation
      created = Person.where(created_at: since..).count

      Metric.new(
        key: :profile_creation,
        label: "Profiles created, eligible current students",
        value: eligible_students ? percent(created, eligible_students) : created,
        unit: eligible_students ? "%" : "profiles",
        target: 40, stretch: 60,
        note: eligible_students ? nil : "Pass eligible_students: for a rate; OQ-3 has no enrolment feed."
      )
    end

    def profile_completeness
      people = Person.listed.where(created_at: since..).to_a
      return empty(:profile_completeness, "Profile completeness >= 60%", 70, 85) if people.empty?

      above = people.count { |person| person.completeness >= 60 }

      Metric.new(
        key: :profile_completeness, label: "Profile completeness >= 60% among created",
        value: percent(above, people.size), unit: "%", target: 70, stretch: 85
      )
    end

    def weekly_search_sessions
      weeks = (window / 1.week).to_f
      sessions = Event.named(Event::SEARCH_SESSION_STARTED).since(since).count
      actives = Event.since(since).distinct.count(:person_id)
      return empty(:weekly_search_sessions, "Weekly search sessions per active user", 1.5, 3.0) if actives.zero?

      Metric.new(
        key: :weekly_search_sessions, label: "Weekly search sessions per active user",
        value: (sessions / actives.to_f / weeks).round(2), unit: "per user per week",
        target: 1.5, stretch: 3.0
      )
    end

    # The PRD calls this "the key funnel step — searching without contacting
    # means results are not useful".
    def contact_relay_rate
      searches = Event.named(Event::SEARCH_SESSION_STARTED).since(since).count
      return empty(:contact_relay_rate, "Contact-relay sends per search session", 8, 15) if searches.zero?

      sends = Event.named(Event::CONTACT_REQUEST_SENT).since(since).count

      Metric.new(
        key: :contact_relay_rate, label: "Contact-relay sends per search session",
        value: percent(sends, searches), unit: "%", target: 8, stretch: 15,
        note: "The key funnel step: searching without contacting means results are not useful."
      )
    end

    def current_semester_projects
      current = Semester.find(&:current?)
      return empty(:current_semester_projects, "Current-semester projects listed", 30, 50) if current.nil?

      Metric.new(
        key: :current_semester_projects, label: "Current-semester projects listed",
        value: Project.listed.where(start_semester: current).count, unit: "projects",
        target: 30, stretch: 50,
        note: "Denominator (projects actually registered this semester) is not available to us."
      )
    end

    def zero_result_rate
      searches = Event.named(Event::SEARCH_SESSION_STARTED).since(since).count
      return empty(:zero_result_rate, "Zero-result search rate", 20, 10) if searches.zero?

      zeroes = Event.named(Event::SEARCH_ZERO_RESULTS).since(since).count

      Metric.new(
        key: :zero_result_rate, label: "Zero-result search rate (lower is better)",
        value: percent(zeroes, searches), unit: "%", target: 20, stretch: 10,
        note: "Directly measures corpus adequacy."
      )
    end

    # The number behind the investor feature's kill criterion. Reported as
    # investors carrying a publishable aggregate rather than as a raw rating
    # count, because that is what a founder actually gets: ten ratings spread
    # across ten firms is ten unanswerable single opinions, and zero coverage.
    def investor_coverage
      rated = InvestorRating.visible
        .group(:investor_id).having("COUNT(*) >= ?", InvestorPresenter::MIN_RATINGS_FOR_AGGREGATE)
        .count.size

      Metric.new(
        key: :investor_coverage,
        label: "Investors with a publishable aggregate (#{InvestorPresenter::MIN_RATINGS_FOR_AGGREGATE}+ ratings)",
        value: rated, unit: "investors", target: 15, stretch: 40,
        note: "Below the README's kill criterion at month 6, remove the feature. " \
          "A database of four rated firms is read as the whole picture."
      )
    end

    def percent(part, whole)
      return 0.0 if whole.to_i.zero?

      ((part.to_f / whole) * 100).round(1)
    end

    def empty(key, label, target, stretch)
      Metric.new(key: key, label: label, value: nil, unit: nil, target: target, stretch: stretch,
        note: "No data yet.")
    end
  end
end
