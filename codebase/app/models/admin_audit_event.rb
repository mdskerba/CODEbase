# P0-10 AC 4. Append-only, enforced by a database trigger rather than by a
# Ruby callback — a moderator able to edit or delete their own actions would
# make the log worthless as accountability.
#
# `actor_name` is denormalised because the log has to outlive the actor: an
# administrator who later erases their own account must not take the record of
# their moderation decisions with them.
class AdminAuditEvent < ApplicationRecord
  SUSPEND_PERSON = "suspend_person".freeze
  UNSUSPEND_PERSON = "unsuspend_person".freeze
  SUSPEND_PROJECT = "suspend_project".freeze
  DISMISS_REPORT = "dismiss_report".freeze
  ACTION_REPORT = "action_report".freeze
  GRANT_ROLE = "grant_role".freeze
  REVOKE_ROLE = "revoke_role".freeze
  ERASE_ACCOUNT = "erase_account".freeze
  HIDE_RATING = "hide_rating".freeze
  UNHIDE_RATING = "unhide_rating".freeze
  PUBLISH_INVESTOR = "publish_investor".freeze
  DECLINE_INVESTOR = "decline_investor".freeze
  MERGE_INVESTOR = "merge_investor".freeze

  belongs_to :actor, class_name: "Person", optional: true

  validates :actor_name, :action, presence: true

  scope :newest_first, -> { order(created_at: :desc) }

  def readonly?
    persisted?
  end

  def self.record!(action:, actor:, target: nil, reason: nil, **metadata)
    create!(
      action: action,
      actor: actor,
      actor_name: actor&.full_name || "system",
      target_type: target&.class&.name,
      target_id: target&.id,
      target_label: target_label_for(target),
      reason: reason,
      metadata: metadata,
      created_at: Time.current
    )
  end

  def self.target_label_for(target)
    case target
    when Person then target.full_name
    when Project then target.title
    when Report then "Report #{target.id}"
    when Investor then target.name
    # Named for the firm, not for the author. The log has to stay readable after
    # the author erases their account, and "Rating of Cherry Ventures" is what a
    # moderator reviewing their own past decisions is actually looking for.
    when InvestorRating then "Rating of #{target.investor&.name}"
    end
  end
end
