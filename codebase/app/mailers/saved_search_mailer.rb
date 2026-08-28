class SavedSearchMailer < ApplicationMailer
  def alert(saved_search, matches)
    @saved_search = saved_search
    @person = saved_search.person
    @people = matches[:people] || []
    @projects = matches[:projects] || []
    @search_url = root_url + "?" + saved_search.query_params.to_query
    @settings_url = saved_searches_url

    mail to: @person.contact_email, subject: subject_for
  end

  private

  # Names the saved search and says how many, so the recipient can tell at a
  # glance whether it is worth opening.
  def subject_for
    count = @people.size + @projects.size
    "#{count} new #{'match'.pluralize(count)} for \"#{@saved_search.name}\""
  end
end
