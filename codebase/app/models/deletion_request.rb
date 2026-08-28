# Art. 17, confirmed by email before anything happens (P0-9 AC 4).
#
# The confirmation step exists because erasure is irreversible and a
# hijacked session should not be able to destroy someone's account with one
# click. It also gives the member a moment to change their mind.
class DeletionRequest < ApplicationRecord
  CONFIRMATION_WINDOW = 7.days

  belongs_to :person

  validates :confirmation_token, presence: true, uniqueness: true

  scope :pending, -> { where(confirmed_at: nil, executed_at: nil) }

  before_validation do
    self.confirmation_token ||= SecureRandom.urlsafe_base64(32)
    self.requested_at ||= Time.current
  end

  def expired?
    requested_at < CONFIRMATION_WINDOW.ago
  end

  def confirmable?
    confirmed_at.nil? && executed_at.nil? && !expired?
  end
end
