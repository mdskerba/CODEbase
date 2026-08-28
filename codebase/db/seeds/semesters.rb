# Semesters are a controlled vocabulary: Semester.parse looks records up and
# refuses to create them, so the range has to be seeded ahead of the cohorts
# that reference it. Extend FUTURE_YEARS rather than letting users type one in.
module Seeds
  module Semesters
    FIRST_YEAR = 2018
    LAST_YEAR = 2028

    # CODE's teaching calendar, approximately: winter runs October-March,
    # summer April-September.
    def self.call(io: $stdout)
      created = 0

      (FIRST_YEAR..LAST_YEAR).each do |year|
        created += 1 if upsert("summer", year, Date.new(year, 4, 1), Date.new(year, 9, 30))
        created += 1 if upsert("winter", year, Date.new(year, 10, 1), Date.new(year + 1, 3, 31))
      end

      io.puts "  semesters: #{Semester.count} total (#{created} new)"
    end

    def self.upsert(season, year, starts_on, ends_on)
      semester = Semester.find_or_initialize_by(season: season, year: year)
      was_new = semester.new_record?
      semester.update!(starts_on: starts_on, ends_on: ends_on)
      was_new
    end
  end
end
