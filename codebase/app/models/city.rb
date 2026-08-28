# Cities are seeded from a curated list committed to the repo, never looked up
# through a geocoding API. A third-party geocoder would mean sending a member's
# stated location to an external processor on every profile save — an AVV, a
# likely third-country transfer, and an entry in the Art. 30 register, all to
# resolve a city name we can ship as a CSV.
class City < ApplicationRecord
  # Below this the trigram match returns noise rather than near-misses.
  SIMILARITY_THRESHOLD = 0.3

  has_many :people, dependent: :nullify

  validates :name, presence: true
  validates :country, presence: true
  validates :country_code, presence: true, length: { is: 2 }
  validates :name, uniqueness: { scope: :country_code }
  validates :lat, presence: true, numericality: { greater_than_or_equal_to: -90, less_than_or_equal_to: 90 }
  validates :lng, presence: true, numericality: { greater_than_or_equal_to: -180, less_than_or_equal_to: 180 }

  normalizes :country_code, with: ->(value) { value.to_s.strip.upcase }

  # Prefix match first (what an autocomplete needs), trigram similarity second
  # (so "Munch" still finds Munich). Ordered by prefix hits, then closeness.
  scope :search, ->(query) {
    term = query.to_s.strip
    next none if term.blank?

    where("name ILIKE :prefix OR similarity(name, :term) > :threshold",
      prefix: "#{sanitize_sql_like(term)}%", term: term, threshold: SIMILARITY_THRESHOLD)
      .order(Arel.sql(sanitize_sql_array([
        "(name ILIKE ?) DESC, similarity(name, ?) DESC, name ASC",
        "#{sanitize_sql_like(term)}%", term
      ])))
  }

  def label = "#{name}, #{country}"

  def to_s = label
end
