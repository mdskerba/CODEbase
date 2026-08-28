class SavedSearchesController < ApplicationController
  def index
    render inertia: "Settings/SavedSearches", props: {
      savedSearches: current_person.saved_searches.order(:created_at).map { |s| payload(s) },
      maxSearches: SavedSearch::MAX_PER_PERSON
    }
  end

  def create
    saved_search = current_person.saved_searches.new(
      name: params[:name],
      query_params: Search::Filters.new(params.fetch(:query, {})).to_params,
      alert_enabled: params.fetch(:alert_enabled, true)
    )

    if saved_search.save
      redirect_back fallback_location: root_path,
        notice: "Saved. We will email you when something new matches."
    else
      redirect_back fallback_location: root_path,
        alert: saved_search.errors.full_messages.to_sentence
    end
  end

  def update
    saved_search = current_person.saved_searches.find(params[:id])
    saved_search.update(alert_enabled: params[:alert_enabled])

    redirect_to saved_searches_path, notice: "Updated."
  end

  def destroy
    current_person.saved_searches.find(params[:id]).destroy
    redirect_to saved_searches_path, notice: "Deleted."
  end

  private

  def payload(saved_search)
    {
      id: saved_search.id,
      name: saved_search.name,
      path: saved_search.path,
      alertEnabled: saved_search.alert_enabled,
      lastAlertedAt: saved_search.last_alerted_at&.iso8601
    }
  end
end
