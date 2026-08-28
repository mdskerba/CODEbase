# Evidence of what a member agreed to, and when (GDPR Art. 6(1)(a), Art. 7(1)).
#
# Granular and per-purpose, never one blanket checkbox. Append-only: withdrawal
# is a new row with granted = false, and a database trigger rejects UPDATE, so
# the history cannot be quietly rewritten.
class Consent < ApplicationRecord
  # Participation is voluntary and enrolment must not imply membership, so
  # directory_profile is the purpose that makes a Person exist at all. Without
  # it there is no profile, and withdrawing it removes them from search.
  # `investor_ratings` is asked for at the point of writing a first rating, not
  # in the onboarding gate. Consenting to appear in a directory is not the same
  # as consenting to publish attributed opinions about firms under your own
  # name, and a member who never raises money should never be asked.
  #
  # Withdrawing it withdraws their ratings, in the same request — the same shape
  # as directory_profile flipping `directory_listed`.
  PURPOSES = %w[directory_profile contact_relay digest_email investor_ratings].freeze
  REQUIRED_PURPOSE = "directory_profile".freeze

  # The subset the onboarding gate actually puts in front of a new member.
  #
  # This is not the same list, and the difference is load-bearing. RegisterPerson
  # records a row for every purpose OFFERED, including the declines, because "a
  # missing row and a 'no' are different facts, and only one of them is evidence
  # we asked". A decline stored for a purpose nobody was ever shown would be
  # evidence of a question that was never put — which is worse than no row at
  # all. `investor_ratings` is asked for at the point of writing a first rating,
  # so it is deliberately absent here.
  ONBOARDING_PURPOSES = %w[directory_profile contact_relay digest_email].freeze

  belongs_to :person

  validates :purpose, presence: true, inclusion: { in: PURPOSES }
  validates :policy_version, presence: true
  validates :recorded_at, presence: true
  validates :granted, inclusion: { in: [ true, false ] }

  scope :for_purpose, ->(purpose) { where(purpose: purpose) }
  scope :most_recent_first, -> { order(recorded_at: :desc, created_at: :desc) }

  before_validation do
    self.recorded_at ||= Time.current
    self.policy_version ||= PrivacyPolicy::CURRENT_VERSION
  end

  # Deliberately blows up rather than silently no-oping, so a bug that tries to
  # mutate consent history is loud.
  def readonly?
    persisted?
  end

  # The current state of one purpose is simply its most recent record.
  def self.granted?(person, purpose)
    for_purpose(purpose).where(person: person).most_recent_first.first&.granted == true
  end

  def self.record!(person:, purpose:, granted:, ip: nil, user_agent: nil, policy_version: nil)
    create!(
      person: person,
      purpose: purpose.to_s,
      granted: granted,
      policy_version: policy_version || PrivacyPolicy::CURRENT_VERSION,
      recorded_at: Time.current,
      ip: ip,
      user_agent: user_agent.to_s.first(255).presence
    )
  end
end
