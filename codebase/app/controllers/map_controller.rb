# P1-4: "I'm moving to Amsterdam, who's there."
#
# Aggregated server-side so the browser never receives a list of people with
# coordinates attached. It gets city totals, which is all the map needs and a
# good deal less than a per-person feed would disclose.
class MapController < ApplicationController
  # Below this, a "city" is one identifiable person with a pin on them. On a
  # campus of a few hundred that is a location disclosure dressed up as a
  # statistic, so small cities are aggregated away rather than plotted.
  MINIMUM_PER_CITY = 2

  def index
    render inertia: "Map/Index", props: {
      cities: city_payload,
      hiddenCount: hidden_count,
      minimumPerCity: MINIMUM_PER_CITY,
      totalWithCity: visible_scope.count
    }
  end

  private

  # Respects each member's own visibility setting for `city`: someone who set
  # it to hidden is not on the map, and someone who set it to alumni-only is
  # only on an alumnus's map.
  def visible_scope
    scope = Person.listed.where.not(city_id: nil)

    levels = [ Privacy::Visibility::ALL_MEMBERS ]
    levels << Privacy::Visibility::ALUMNI_ONLY if current_person.alumnus?

    scope.where(
      "COALESCE(field_visibility->>'city', ?) IN (?)",
      Privacy::Visibility::DEFAULT_LEVEL, levels
    )
  end

  def counts_by_city
    @counts_by_city ||= visible_scope.group(:city_id).count
  end

  def city_payload
    plottable = counts_by_city.select { |_id, count| count >= MINIMUM_PER_CITY }
    return [] if plottable.empty?

    City.where(id: plottable.keys).map do |city|
      {
        id: city.id,
        name: city.name,
        country: city.country,
        lat: city.lat.to_f,
        lng: city.lng.to_f,
        count: plottable[city.id]
      }
    end.sort_by { |city| -city[:count] }
  end

  def hidden_count
    counts_by_city.values.select { |count| count < MINIMUM_PER_CITY }.sum
  end
end
