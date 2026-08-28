# P1-1's alerting half.
#
# Only genuinely new matches are sent. The failure mode this avoids is the one
# that kills alert emails everywhere: re-sending the same result every week
# until the recipient filters the domain, taking the sign-in emails with it.
class SavedSearchAlertJob < ApplicationJob
  queue_as :default

  def perform
    sent = 0

    SavedSearch.alerting.includes(:person).find_each do |saved_search|
      person = saved_search.person
      next unless person.wants_digest? || person.contact_email.present?
      next if person.suspended?

      matches = new_matches_for(saved_search)
      next if matches.empty?

      SavedSearchMailer.alert(saved_search, matches).deliver_now

      # The watermark moves to now, not to the newest match: anything created
      # while this ran is caught next time rather than skipped.
      saved_search.update_columns(alert_watermark: Time.current, last_alerted_at: Time.current)
      sent += 1
    rescue StandardError => e
      Rails.logger.error("[alerts] failed for saved_search #{saved_search.id}: #{e.message}")
    end

    Rails.logger.info("[alerts] sent=#{sent}")
  end

  private

  # Runs the member's own saved query, then keeps only records created since
  # the watermark. Reusing Search::Query rather than reimplementing the filter
  # logic means an alert can never disagree with what the directory shows.
  def new_matches_for(saved_search)
    result = Search::Query.call(
      viewer: saved_search.person,
      filters: saved_search.query_params,
      limit: 25
    )

    since = saved_search.alert_watermark

    {
      people: result.people.select { |person| person.created_at > since },
      projects: result.projects.select { |project| project.created_at > since }
    }.reject { |_key, value| value.empty? }
  end
end
