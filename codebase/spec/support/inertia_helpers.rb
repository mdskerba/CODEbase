# Reads the props an Inertia response actually carries.
#
# Request specs cannot assert on rendered React: inertia_rails ships the page as
# JSON in a `data-page` attribute and the components render in the browser. So
# `expect(response.body).to include("Show all")` does not fail when the feature
# is broken — it fails always, and its negation passes always, which is worse.
# Assert against the props instead.
module InertiaHelpers
  def inertia_page
    payload = response.body[/data-page="([^"]*)"/, 1]
    raise "response carries no Inertia page (status #{response.status})" if payload.nil?

    JSON.parse(CGI.unescapeHTML(payload))
  end

  def inertia_props = inertia_page.fetch("props")
  def inertia_component = inertia_page.fetch("component")
end

RSpec.configure do |config|
  config.include InertiaHelpers, type: :request
end
