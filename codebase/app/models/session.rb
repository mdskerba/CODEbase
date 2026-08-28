# Server-side sessions, so logout genuinely invalidates (P0-1 AC 6) and so an
# administrator suspending an account or a member erasing it can end every live
# session immediately. A signed cookie alone could do none of those things.
class Session < ApplicationRecord
  INACTIVITY_WINDOW = 30.days

  belongs_to :person

  validates :token_digest, presence: true, uniqueness: true
  validates :last_active_at, :expires_at, presence: true

  scope :active, -> { where(revoked_at: nil).where(expires_at: Time.current..) }

  def active?
    revoked_at.nil? && expires_at.future?
  end

  def revoke!
    update!(revoked_at: Time.current) if revoked_at.nil?
  end

  def touch_activity!
    now = Time.current
    update_columns(last_active_at: now, expires_at: now + INACTIVITY_WINDOW, updated_at: now)
  end
end
