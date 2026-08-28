# The directory itself (P0-4). This is the root of the application.
class DirectoryController < ApplicationController
  def index
    filters = Search::Filters.new(params)
    result = Search::Query.call(viewer: current_person, filters: filters.to_params)

    record_search_events(filters, result)

    render inertia: "Directory/Index", props: {
      # AC 4: the active filters come back out exactly as they went in, so the
      # URL a member shares reproduces what they were looking at.
      filters: filters.to_params,
      people: result.people.filter_map { |person| PersonPresenter.new(person, viewer: current_person).as_json },
      projects: result.projects.filter_map { |project| ProjectPresenter.new(project, viewer: current_person).as_json },
      counts: { people: result.people_count, projects: result.projects_count },
      facets: result.facets,
      advice: advice_payload(result.advice),
      programmeLabels: programme_labels
    }
  end

  private

  # Only a search with something in it counts as a session — otherwise every
  # visit to the directory home would inflate the denominator of the
  # contact-relay funnel and make it look worse than it is.
  def record_search_events(filters, result)
    return unless filters.any?

    Event.record(Event::SEARCH_SESSION_STARTED,
      person: current_person,
      session_key: search_session_key,
      facet_count: filters.facet_count,
      has_query: filters.query.present?)

    return unless result.people_count.zero? && result.projects_count.zero?

    Event.record(Event::SEARCH_ZERO_RESULTS,
      person: current_person,
      session_key: search_session_key,
      facet_count: filters.facet_count)
  end

  # A stable key for the current visit, so "sends per search session" is
  # answerable. Random and stored in the session — it identifies a visit, not
  # a person, and it dies with the session.
  def search_session_key
    session[:search_session_key] ||= SecureRandom.uuid
  end

  def advice_payload(advice)
    return nil if advice.nil?

    {
      loosenFacet: advice.loosen_facet,
      loosenLabel: advice.loosen_label,
      recoveredCount: advice.recovered_count,
      nearestTags: advice.nearest_tags
    }
  end

  def programme_labels
    {
      "se" => "Software Engineering",
      "ddi" => "Digital Design & Innovation",
      "bme" => "Business & Marketing Engineering",
      "msc_tm" => "MSc Technology & Management"
    }
  end
end
