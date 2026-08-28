# Coordinates ship with the repo rather than coming from a geocoding API. See
# the note on City: a geocoder would put a member's stated location through an
# external processor on every save, for something a 260-row CSV answers.
#
# The list is weighted towards Europe (where CODE's alumni actually are) with
# enough global coverage that someone in São Paulo or Singapore is not stuck.
module Seeds
  module Cities
    DATA_FILE = Rails.root.join("db/seeds/data/cities.csv")

    def self.call(io: $stdout)
      require "csv"
      created = 0

      CSV.foreach(DATA_FILE, headers: true) do |row|
        city = City.find_or_initialize_by(
          name: row.fetch("name"),
          country_code: row.fetch("country_code").upcase
        )
        created += 1 if city.new_record?

        city.update!(
          country: row.fetch("country"),
          lat: row.fetch("lat"),
          lng: row.fetch("lng")
        )
      end

      io.puts "  cities: #{City.count} total (#{created} new)"
    end
  end
end
