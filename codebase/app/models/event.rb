# First-party instrumentation for §7's success metrics.
#
# Deliberately narrow: a fixed set of named events with small property hashes,
# not a general-purpose tracker. Everything here exists to answer one of the
# metrics the PRD commits to checking against the kill criteria at month six.
class Event < ApplicationRecord
  # The six leading indicators from §7. Anything not on this list is not
  # collected — an event with no metric behind it is just data we now have to
  # justify holding.
  PROFILE_CREATED = "profile_created".freeze
  PROFILE_COMPLETENESS = "profile_completeness".freeze
  SEARCH_SESSION_STARTED = "search_session_started".freeze
  SEARCH_ZERO_RESULTS = "search_zero_results".freeze
  CONTACT_REQUEST_SENT = "contact_request_sent".freeze
  PROJECT_LISTED = "project_listed".freeze

  # Not one of §7's six. It is here because the investor feature carries its own
  # kill criterion in the README — a reputation system nobody contributes to is
  # worse than none, because four ratings read as the whole picture — and that
  # criterion needs a number behind it. Same rule as the rest of this list: if
  # the metric were dropped, this would be dropped with it.
  INVESTOR_RATING_SUBMITTED = "investor_rating_submitted".freeze

  NAMES = [
    PROFILE_CREATED, PROFILE_COMPLETENESS, SEARCH_SESSION_STARTED,
    SEARCH_ZERO_RESULTS, CONTACT_REQUEST_SENT, PROJECT_LISTED,
    INVESTOR_RATING_SUBMITTED
  ].freeze

  belongs_to :person, optional: true

  validates :name, presence: true, inclusion: { in: NAMES }
  validates :occurred_at, presence: true

  scope :named, ->(name) { where(name: name) }
  scope :since, ->(time) { where(occurred_at: time..) }
  scope :between, ->(range) { where(occurred_at: range) }

  before_validation { self.occurred_at ||= Time.current }

  # Never raises. Instrumentation that can break a request is worse than
  # instrumentation that occasionally misses a row.
  def self.record(name, person: nil, session_key: nil, **properties)
    create!(
      name: name,
      person: person,
      session_key: session_key,
      properties: properties,
      occurred_at: Time.current
    )
  rescue StandardError => e
    Rails.logger.warn("[events] failed to record #{name}: #{e.class}: #{e.message}")
    nil
  end
end
