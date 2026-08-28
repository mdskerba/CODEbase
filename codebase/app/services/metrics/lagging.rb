module Metrics
  # §7's lagging indicators (months 3-12), plus the kill criteria.
  #
  # Depends on M2 (credentials) and M7 (freshness), which is why it lands after
  # them rather than alongside Metrics::Leading.
  class Lagging
    Metric = Struct.new(:key, :label, :value, :unit, :target, :stretch, :note, keyword_init: true)

    def call
      [
        ninety_day_return,
        profiles_edited_recently,
        alumni_with_durable_credential,
        median_search_to_contact
      ]
    end

    # §7: "Kill criteria — decide these now, before launch, when you are not
    # emotionally invested. If at month 6: profile creation is below 20%, OR
    # 90-day return is below 15%, OR contact-relay send rate is below 3% — stop
    # feature work and either pivot toward the project archive or shut it down."
    #
    # Reported as a plain verdict rather than a number to interpret, because the
    # entire point of writing them down in advance was to remove the wriggle
    # room at the moment of decision.
    KillCriteria = Struct.new(:breached, :reasons, :months_since_launch, keyword_init: true)

    def kill_criteria(eligible_students: nil, launched_at: nil)
      reasons = []

      leading = Metrics::Leading.new(window: 180.days, eligible_students: eligible_students).call
      creation = leading.find { |m| m.key == :profile_creation }
      relay = leading.find { |m| m.key == :contact_relay_rate }
      retention = ninety_day_return

      if eligible_students && creation.value && creation.value < 20
        reasons << "Profile creation is #{creation.value}%, below the 20% floor"
      end

      if retention.value && retention.value < 15
        reasons << "90-day return is #{retention.value}%, below the 15% floor"
      end

      if relay.value && relay.value < 3
        reasons << "Contact-relay send rate is #{relay.value}%, below the 3% floor"
      end

      KillCriteria.new(
        breached: reasons.any?,
        reasons: reasons,
        months_since_launch: launched_at ? ((Time.current - launched_at) / 1.month).floor : nil
      )
    end

    private

    def ninety_day_return
      cohort = Person.where(created_at: 180.days.ago..90.days.ago)
      return empty(:ninety_day_return, "90-day return rate", 35, 50) if cohort.empty?

      returned = cohort.where("last_seen_at >= created_at + INTERVAL '90 days'").count

      Metric.new(key: :ninety_day_return, label: "90-day return rate",
        value: percent(returned, cohort.count), unit: "%", target: 35, stretch: 50)
    end

    # G4, and the measure of whether the freshness loop is working at all.
    def profiles_edited_recently
      listed = Person.listed
      return empty(:freshness, "Profiles confirmed in trailing 180 days", 50, 70) if listed.empty?

      fresh = listed.where(freshness_confirmed_at: 180.days.ago..).count

      Metric.new(key: :freshness, label: "Profiles confirmed in trailing 180 days (G4)",
        value: percent(fresh, listed.count), unit: "%", target: 50, stretch: 70)
    end

    # G2. The number that decides whether the alumni half of this directory
    # exists at all in three years.
    def alumni_with_durable_credential
      alumni = Person.listed.where(status: "alumnus").to_a
      return empty(:durable_credential, "Alumni with a non-university credential", 60, 80) if alumni.empty?

      durable = alumni.count(&:durable_without_workspace?)

      Metric.new(key: :durable_credential,
        label: "Alumni with a non-university credential (G2)",
        value: percent(durable, alumni.size), unit: "%", target: 60, stretch: 80,
        note: "If this is low, the graduation prompt is not landing — and it cannot be fixed retroactively.")
    end

    # G1. Instrumented half only; the PRD also calls for moderated testing,
    # which no rake task can do.
    def median_search_to_contact
      pairs = Event.named(Event::CONTACT_REQUEST_SENT).where.not(session_key: nil)
        .pluck(:session_key, :occurred_at)

      return empty(:search_to_contact, "Median search-to-contact time", 180, 90) if pairs.empty?

      starts = Event.named(Event::SEARCH_SESSION_STARTED)
        .where(session_key: pairs.map(&:first))
        .group(:session_key).minimum(:occurred_at)

      durations = pairs.filter_map do |session_key, sent_at|
        started = starts[session_key]
        next if started.nil?

        sent_at - started
      end

      return empty(:search_to_contact, "Median search-to-contact time", 180, 90) if durations.empty?

      sorted = durations.sort
      median = sorted[sorted.size / 2]

      Metric.new(key: :search_to_contact, label: "Median search-to-contact time (G1)",
        value: median.round, unit: "seconds", target: 180, stretch: 90,
        note: "Instrumented only. The PRD also asks for moderated testing.")
    end

    def percent(part, whole)
      return 0.0 if whole.to_i.zero?

      ((part.to_f / whole) * 100).round(1)
    end

    def empty(key, label, target, stretch)
      Metric.new(key: key, label: label, value: nil, unit: nil, target: target,
        stretch: stretch, note: "No data yet.")
    end
  end
end
