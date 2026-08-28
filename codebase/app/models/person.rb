# The first-party identity that everything else hangs off. Deliberately NOT the
# Google account: a Person owns many Identities, so losing Workspace access at
# graduation costs a credential, not the account (P0-1, G2).
class Person < ApplicationRecord
  STATUSES = %w[student alumnus paused].freeze
  PROGRAMMES = %w[se ddi bme msc_tm].freeze
  STATUS_SOURCES = %w[self_declared enrolment_record].freeze

  # P0-2's enum, verbatim. Hyphenated rather than snake_cased because these
  # values appear in shareable filter URLs (P0-4 AC 4) and are read by humans.
  LOOKING_FOR_OPTIONS = %w[
    co-founder teammates mentor mentee internship thesis-partner testers nothing-right-now
  ].freeze

  LOOKING_FOR_LABELS = {
    "co-founder" => "A co-founder",
    "teammates" => "Teammates",
    "mentor" => "A mentor",
    "mentee" => "A mentee",
    "internship" => "An internship",
    "thesis-partner" => "A thesis partner",
    "testers" => "Testers",
    "nothing-right-now" => "Nothing right now"
  }.freeze

  MAX_CAN_HELP_WITH = 5
  MAX_BIO_LENGTH = 2000
  MAX_HEADLINE_LENGTH = 120

  # P0-7: prompt after 180 days, mark as possibly stale after 18 months.
  FRESHNESS_PROMPT_AFTER = 180.days
  STALE_AFTER = 18.months

  # Used only by the contact relay (P0-6) and never rendered. Encrypted because
  # it is the one address we promise not to show anyone.
  encrypts :contact_email

  enum :status, STATUSES.index_by(&:itself), validate: true
  enum :programme, PROGRAMMES.index_by(&:itself), validate: { allow_nil: true }, prefix: true

  belongs_to :cohort, class_name: "Semester", optional: true
  belongs_to :graduation_semester, class_name: "Semester", optional: true
  belongs_to :city, optional: true

  has_one_attached :photo

  has_many :identities, dependent: :destroy
  has_many :sessions, dependent: :destroy
  has_many :person_roles, dependent: :destroy
  has_many :consents, dependent: :destroy
  has_many :taggings, as: :taggable, dependent: :destroy
  has_many :tags, through: :taggings

  has_many :project_memberships, class_name: "ProjectMembership", dependent: :restrict_with_exception

  has_many :sent_contact_requests, class_name: "ContactRequest", foreign_key: :sender_id,
    dependent: :destroy, inverse_of: :sender
  has_many :received_contact_requests, class_name: "ContactRequest", foreign_key: :recipient_id,
    dependent: :destroy, inverse_of: :recipient
  has_many :contact_blocks, class_name: "ContactBlock", foreign_key: :blocker_id,
    dependent: :destroy, inverse_of: :blocker

  # Ratings this person wrote. `dependent: :destroy` rather than the nullify or
  # anonymise used elsewhere: see the note in Privacy::Eraser for why erasure
  # takes ratings with it while it leaves project credits behind.
  has_many :investor_ratings, class_name: "InvestorRating", foreign_key: :author_id,
    dependent: :destroy, inverse_of: :author

  has_many :saved_searches, dependent: :destroy
  has_many :data_exports, dependent: :destroy
  has_many :deletion_requests, dependent: :destroy
  has_many :reports_filed, class_name: "Report", foreign_key: :reporter_id,
    dependent: :nullify, inverse_of: :reporter

  # Confirmed only. An unconfirmed invitation must not put a project on
  # someone's profile (P0-3 AC 2, story 17).
  has_many :projects, -> { merge(ProjectMembership.confirmed).kept },
    through: :project_memberships, source: :project

  validates :full_name, presence: true
  validates :headline, length: { maximum: MAX_HEADLINE_LENGTH }
  validates :bio, length: { maximum: MAX_BIO_LENGTH }
  validates :status_source, inclusion: { in: STATUS_SOURCES }

  validate :can_help_with_within_limit
  validate :looking_for_from_vocabulary
  validate :field_visibility_is_well_formed

  normalizes :country, with: ->(value) { value.to_s.strip.presence }

  scope :active, -> { where(suspended_at: nil) }
  scope :suspended, -> { where.not(suspended_at: nil) }

  # What search and the directory read. Withdrawing directory consent flips
  # `directory_listed` in the same request, so the profile leaves search
  # immediately rather than merely "within 60 seconds" (P0-9 AC 2).
  scope :listed, -> { active.where(directory_listed: true) }

  # Rebuilt on every save so the index cannot drift from the record. This runs
  # after_commit rather than before_save because it writes with update_all, and
  # because a visibility change alters the documents without changing any of
  # the indexed fields themselves.
  after_commit :rebuild_search_documents, on: %i[create update]

  def suspended? = suspended_at.present?

  # Whether an introduction can reach this person at all (P0-6). Deliberately
  # collapses several distinct reasons into one answer, so a rejected sender
  # cannot tell which applies.
  def accepts_contact?
    return false if suspended?
    return false unless inbound_contact_enabled?
    return false if relay_unsubscribed_at.present?
    return false if contact_email.blank?

    Consent.granted?(self, "contact_relay")
  end

  def relay_unsubscribe_token!
    return relay_unsubscribe_token if relay_unsubscribe_token.present?

    update!(relay_unsubscribe_token: SecureRandom.urlsafe_base64(24))
    relay_unsubscribe_token
  end

  # P0-8 AC 1: opt-in, unchecked by default, and separately consented. A digest
  # nobody agreed to is unsolicited mail, and it also trains people to filter
  # the domain — which costs the magic-link emails too.
  def wants_digest?
    return false if suspended?
    return false if digest_frequency == "never"
    return false if contact_email.blank?

    Consent.granted?(self, "digest_email")
  end

  def digest_unsubscribe_token!
    return digest_unsubscribe_token if digest_unsubscribe_token.present?

    update!(digest_unsubscribe_token: SecureRandom.urlsafe_base64(24))
    digest_unsubscribe_token
  end

  # P0-7 AC 3: "may be out of date" is a marker and a ranking demotion. It is
  # explicitly never a reason to hide or delete a profile — a stale profile is
  # still the only route to that person.
  def stale?
    reference = freshness_confirmed_at || updated_at
    reference.present? && reference < STALE_AFTER.ago
  end

  def due_for_freshness_prompt?
    reference = freshness_confirmed_at || created_at
    return false if reference.blank? || reference > FRESHNESS_PROMPT_AFTER.ago

    freshness_prompted_at.blank? || freshness_prompted_at < 30.days.ago
  end

  def skill_tags
    tags.select { |tag| tag.kind == "skill" || tag.kind == "tech" }
  end

  # G2's measure: can this person still get in once IT deactivates their
  # @code.berlin account? An unverified address does not count — we have no
  # evidence they can read it.
  def durable_without_workspace?
    identities.any? { |identity| !identity.workspace? && identity.email_verified_at.present? }
  end

  def workspace_identity = identities.find(&:workspace?)

  def roles = person_roles.active.pluck(:role)
  def role?(role) = person_roles.active.exists?(role: role.to_s)
  def admin? = role?("admin")
  def moderator? = role?("admin") || role?("moderator")

  def grant_role!(role, granted_by: nil)
    person_roles.find_or_create_by!(role: role.to_s, revoked_at: nil) do |person_role|
      person_role.granted_at = Time.current
      person_role.granted_by = granted_by
    end
  end

  def revoke_role!(role)
    person_roles.active.where(role: role.to_s).update_all(revoked_at: Time.current)
  end

  # Owner-only (P0-2 AC 5). Weighted rather than a flat count: a headline and a
  # can-help-with are what make a profile findable and actionable, so they are
  # worth more than a pronoun field.
  COMPLETENESS_WEIGHTS = {
    "headline" => 20,
    "can_help_with" => 20,
    "programme" => 10,
    "cohort" => 10,
    "bio" => 10,
    "skills" => 10,
    "photo" => 5,
    "city" => 5,
    "current_role" => 5,
    "links" => 5
  }.freeze

  def completeness
    filled = COMPLETENESS_WEIGHTS.sum do |field, weight|
      field_filled?(field) ? weight : 0
    end

    filled.clamp(0, 100)
  end

  private

  SEARCH_RELEVANT_COLUMNS = %w[
    full_name headline bio can_help_with looking_for pronouns programme cohort_id
    city_id country current_role_title current_role_org field_visibility
  ].freeze

  def rebuild_search_documents
    return unless previous_changes.keys.intersect?(SEARCH_RELEVANT_COLUMNS) ||
      search_doc_public.nil?

    Search::DocumentBuilder.new(self).call
  end

  def field_filled?(field)
    case field
    when "headline" then headline.present?
    when "can_help_with" then can_help_with.present?
    when "programme" then programme.present?
    when "cohort" then cohort_id.present?
    when "bio" then bio.present?
    when "skills" then taggings.any?
    when "photo" then photo.attached?
    when "city" then city_id.present?
    when "current_role" then current_role_title.present? || current_role_org.present?
    when "links" then links.values.any?(&:present?)
    else false
    end
  end

  def can_help_with_within_limit
    return if can_help_with.size <= MAX_CAN_HELP_WITH

    errors.add(:can_help_with, "is limited to #{MAX_CAN_HELP_WITH} entries")
  end

  def looking_for_from_vocabulary
    invalid = looking_for - LOOKING_FOR_OPTIONS
    return if invalid.empty?

    errors.add(:looking_for, "contains unknown values: #{invalid.join(', ')}")
  end

  def field_visibility_is_well_formed
    field_visibility.each do |field, level|
      unless Privacy::Visibility.controllable?(field)
        errors.add(:field_visibility, "cannot control '#{field}'")
      end

      unless Privacy::Visibility.valid_level?(level)
        errors.add(:field_visibility, "'#{level}' is not a visibility level")
      end
    end
  end
end
