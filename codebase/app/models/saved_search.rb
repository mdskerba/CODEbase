# P1-1: "notify me when someone tagged `rust` joins."
#
# The PRD calls this "the single highest-leverage retention addition after
# P0-7", and the reason is structural: a directory you visit when you need
# something competes with your memory that it exists. A subscription does not.
class SavedSearch < ApplicationRecord
  MAX_PER_PERSON = 10

  belongs_to :person

  validates :name, presence: true, length: { maximum: 80 }
  validate :query_is_not_empty
  validate :within_limit, on: :create

  scope :alerting, -> { where(alert_enabled: true) }

  before_validation do
    self.alert_watermark ||= Time.current
  end

  def filters
    Search::Filters.new(query_params)
  end

  # The saved search as a shareable URL — the same thing the directory produces,
  # so following it lands on exactly the result set the alert is about.
  def path
    "/?#{query_params.to_query}"
  end

  private

  def query_is_not_empty
    return if filters.any?

    errors.add(:base, "A saved search needs at least one filter or a search term")
  end

  def within_limit
    return if person.nil? || person.saved_searches.count < MAX_PER_PERSON

    errors.add(:base, "You can save up to #{MAX_PER_PERSON} searches")
  end
end
