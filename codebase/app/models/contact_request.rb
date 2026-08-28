# One outbound introduction. Not a message, not a thread — see the migration.
class ContactRequest < ApplicationRecord
  MAX_BODY = 500
  DAILY_LIMIT = 5
  WEEKLY_LIMIT = 15

  belongs_to :sender, class_name: "Person"
  belongs_to :recipient, class_name: "Person"

  validates :body, presence: true, length: { maximum: MAX_BODY }
  validate :recipient_is_not_the_sender
  validate :recipient_accepts_contact
  validate :sender_is_not_blocked
  validate :sender_is_within_rate_limits, on: :create

  before_validation { self.sent_at ||= Time.current }

  # `sent_by`, not `from`: Active Record already defines `from` (for SQL FROM
  # clauses) and defining a scope over it raises at class-definition time.
  scope :sent_by, ->(person) { where(sender: person) }
  scope :in_last, ->(duration) { where(sent_at: duration.ago..) }

  def self.remaining_today(person)
    [ DAILY_LIMIT - sent_by(person).in_last(1.day).count, 0 ].max
  end

  def self.remaining_this_week(person)
    [ WEEKLY_LIMIT - sent_by(person).in_last(1.week).count, 0 ].max
  end

  private

  def recipient_is_not_the_sender
    errors.add(:recipient, "cannot be yourself") if sender_id.present? && sender_id == recipient_id
  end

  # Deliberately vague to the sender: "not accepting" covers disabled inbound,
  # unsubscribed and suspended alike, so the message does not disclose which.
  def recipient_accepts_contact
    return if recipient.nil?
    return if recipient.accepts_contact?

    errors.add(:base, "This member is not accepting introductions right now.")
  end

  def sender_is_not_blocked
    return if sender.nil? || recipient.nil?
    return unless ContactBlock.exists?(blocker: recipient, blocked: sender)

    # Same message as above. A distinct "you are blocked" would tell the sender
    # something the recipient did not agree to share.
    errors.add(:base, "This member is not accepting introductions right now.")
  end

  def sender_is_within_rate_limits
    return if sender.nil?

    if self.class.sent_by(sender).in_last(1.day).count >= DAILY_LIMIT
      errors.add(:base, "You have reached the limit of #{DAILY_LIMIT} introductions per day.")
    elsif self.class.sent_by(sender).in_last(1.week).count >= WEEKLY_LIMIT
      errors.add(:base, "You have reached the limit of #{WEEKLY_LIMIT} introductions per week.")
    end
  end
end
