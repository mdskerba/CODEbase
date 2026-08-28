# P0-10 AC 1: "Any profile or project can be reported with a reason from a
# fixed list plus free text."
#
# Story 16 is the point: someone impersonated, or misattributed, needs a route
# to correction that is not "email an administrator and hope".
class Report < ApplicationRecord
  REASONS = %w[inaccurate impersonation abusive spam not_a_member other].freeze
  STATES = %w[open actioned dismissed].freeze

  REASON_LABELS = {
    "inaccurate" => "The information is inaccurate",
    "impersonation" => "This is not who it says it is",
    "abusive" => "Abusive or harassing content",
    "spam" => "Spam or advertising",
    "not_a_member" => "This person is not a CODE member",
    "other" => "Something else"
  }.freeze

  enum :reason, REASONS.index_by(&:itself), validate: true, prefix: :for
  enum :state, STATES.index_by(&:itself), validate: true

  belongs_to :reporter, class_name: "Person", optional: true
  belongs_to :reportable, polymorphic: true
  belongs_to :handled_by, class_name: "Person", optional: true

  validates :details, presence: true, if: :for_other?
  validates :details, length: { maximum: 2000 }

  scope :open_reports, -> { where(state: "open") }
  scope :newest_first, -> { order(created_at: :desc) }

  # AC 2: reports reach a named administrator within 24 hours. Notified on
  # creation rather than on a schedule — a queue nobody is told about is a queue
  # nobody reads.
  after_create_commit :notify_administrator

  def resolve!(state:, by:, resolution: nil)
    update!(state: state, handled_by: by, handled_at: Time.current, resolution: resolution)

    AdminAuditEvent.record!(
      action: state == "actioned" ? AdminAuditEvent::ACTION_REPORT : AdminAuditEvent::DISMISS_REPORT,
      actor: by, target: self, reason: resolution
    )
  end

  private

  def notify_administrator
    ModerationMailer.new_report(self).deliver_later
  rescue StandardError => e
    Rails.logger.error("[moderation] failed to notify about report #{id}: #{e.message}")
  end
end
