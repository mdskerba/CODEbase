# AC 4: "Recipient can block a sender."
#
# One-directional and invisible to the blocked person — they simply see the same
# "not accepting introductions right now" as everyone the recipient has turned
# off. Telling someone they have been blocked is itself a message the recipient
# never agreed to send.
class ContactBlock < ApplicationRecord
  belongs_to :blocker, class_name: "Person"
  belongs_to :blocked, class_name: "Person"

  validates :blocked_id, uniqueness: { scope: :blocker_id }
  validate :cannot_block_yourself

  private

  def cannot_block_yourself
    errors.add(:blocked, "cannot be yourself") if blocker_id == blocked_id
  end
end
