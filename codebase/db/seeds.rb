# Reference data required in every environment. Idempotent by construction, so
# `bin/rails db:seed` is safe to run repeatedly and safe to run in production.
#
# This file seeds VOCABULARY ONLY — semesters, tags, cities. It never creates
# people or projects. Demo content lives behind `bin/rails db:demo:seed` and is
# flagged so it can never be confused with real member data.

require Rails.root.join("db/seeds/semesters")
require Rails.root.join("db/seeds/tags")
require Rails.root.join("db/seeds/cities")
require Rails.root.join("db/seeds/investors")

puts "Seeding shared vocabulary..."

ActiveRecord::Base.transaction do
  Seeds::Semesters.call
  Seeds::Tags.call
  Seeds::Cities.call

  # After cities and tags: investors reference both. Facts about firms only —
  # never a rating, and never a rating about a real firm. See the header of
  # db/seeds/investors.rb.
  Seeds::Investors.call
end

puts "Done."
