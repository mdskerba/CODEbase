# A single shared vocabulary for "when". Cohort, graduation semester and a
# project's semester range all point here, so a filter on WS22 means the same
# thing everywhere in the app.
class Semester < ApplicationRecord
  include Comparable

  # The earliest intake worth representing, and a ceiling that catches typos
  # like a four-digit year pasted into the wrong field.
  YEAR_RANGE = (2010..2100).freeze

  CODE_PATTERN = /\A(WS|SS)(\d{2}|\d{4})\z/i

  enum :season, { winter: "winter", summer: "summer" }, validate: true

  has_many :cohort_members, class_name: "Person", foreign_key: :cohort_id, dependent: :restrict_with_error,
    inverse_of: :cohort

  validates :year, presence: true, inclusion: { in: YEAR_RANGE }
  validates :season, uniqueness: { scope: :year }

  # Summer precedes winter inside a calendar year: SS22 starts in April, WS22
  # in October. Sorting purely by string would put WS22 first and quietly
  # mis-order every cohort list in the app.
  SEASON_ORDER = { "summer" => 0, "winter" => 1 }.freeze

  scope :chronological, -> {
    order(Arel.sql("year ASC, CASE season WHEN 'summer' THEN 0 ELSE 1 END ASC"))
  }

  # Reads the codes people actually type. Returns nil rather than guessing —
  # a silent wrong guess about someone's cohort is worse than a validation error.
  def self.parse(input)
    match = CODE_PATTERN.match(input.to_s.strip)
    return nil if match.nil?

    season = match[1].casecmp("WS").zero? ? "winter" : "summer"
    digits = match[2]
    year = digits.length == 2 ? 2000 + digits.to_i : digits.to_i
    return nil unless YEAR_RANGE.cover?(year)

    find_by(season: season, year: year)
  end

  def code
    "#{winter? ? 'WS' : 'SS'}#{year % 100}"
  end

  def label
    winter? ? "Winter #{year}/#{(year + 1) % 100}" : "Summer #{year}"
  end

  def current?
    return false if starts_on.blank? || ends_on.blank?

    (starts_on..ends_on).cover?(Date.current)
  end

  def <=>(other)
    return nil unless other.is_a?(Semester)

    [ year, SEASON_ORDER.fetch(season) ] <=> [ other.year, SEASON_ORDER.fetch(other.season) ]
  end

  def to_s = code
end
