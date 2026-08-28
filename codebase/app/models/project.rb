# The project archive (P0-3).
#
# Built so a project outlives the people who made it. Per the PRD's §2.2, the
# unsolved problem at CODE is not people-discovery — it is that years of student
# work sit in dormant repositories nobody can find. A project that vanished when
# its last member graduated would reproduce exactly that failure.
class Project < ApplicationRecord
  class NotAMemberError < StandardError; end

  TYPES = %w[study_project startup thesis client_work hackathon side_project].freeze
  STATUSES = %w[active shipped dormant archived].freeze
  VISIBILITIES = %w[all_members alumni_only private].freeze
  LINK_KINDS = %w[repo demo deck writeup].freeze

  MAX_ONE_LINER = 140

  enum :type_of, TYPES.index_by(&:itself), validate: true
  enum :status, STATUSES.index_by(&:itself), validate: true, prefix: :status
  enum :visibility, VISIBILITIES.index_by(&:itself), validate: true, prefix: :visible_to

  belongs_to :start_semester, class_name: "Semester", optional: true
  belongs_to :end_semester, class_name: "Semester", optional: true
  belongs_to :created_by, class_name: "Person", optional: true
  belongs_to :deleted_by, class_name: "Person", optional: true

  has_many :memberships, class_name: "ProjectMembership", dependent: :destroy
  has_many :members, through: :memberships, source: :person
  has_many :taggings, as: :taggable, dependent: :destroy
  has_many :tags, through: :taggings

  has_one_attached :cover_image
  has_many_attached :screenshots

  validates :title, presence: true
  validates :one_liner, presence: true, length: { maximum: MAX_ONE_LINER }
  validate :semester_range_runs_forwards
  validate :looking_for_entries_are_short

  scope :kept, -> { where(deleted_at: nil) }
  scope :listed, -> { kept.where.not(visibility: "private") }
  scope :with_tag, ->(slug) { joins(:tags).where(tags: { slug: slug }) }

  after_commit :rebuild_search_document, on: %i[create update]

  def deleted? = deleted_at.present?

  # Confirmed members only. An unconfirmed invitation is not a credit.
  def confirmed_members
    memberships.confirmed.filter_map(&:person)
  end

  def pending_members
    memberships.pending.filter_map(&:person)
  end

  def membership_for(person)
    memberships.find_by(person: person)
  end

  def member?(person)
    return false if person.nil?

    memberships.confirmed.exists?(person: person)
  end

  # The names shown as credits, including anonymised placeholders for members
  # who have since erased their accounts.
  def credit_list
    memberships.confirmed.map(&:display_name)
  end

  # Returns false rather than raising when the invitation is refused, so the
  # caller can report "already invited" without exception handling.
  #
  # AC 3: a declined invitation cannot be re-triggered BY THE SAME INVITER.
  # A different member may make the offer once — the point is to stop one
  # person nagging, not to bar the person from the project forever.
  def invite!(person, invited_by:, role: nil)
    return false if person.nil?

    existing = membership_for(person)

    if existing
      return false unless existing.declined?
      return false if existing.invited_by_id == invited_by&.id

      existing.update!(state: "pending", invited_by: invited_by, responded_at: nil, role: role)
      return true
    end

    memberships.create!(person: person, invited_by: invited_by, state: "pending", role: role)
    true
  end

  def visible_to?(viewer)
    return false if viewer.nil?
    return false if deleted?
    return true if member?(viewer)

    case visibility
    when "private" then false
    when "alumni_only" then viewer.alumnus?
    else true
    end
  end

  # AC 5, second branch. Soft delete rather than a majority vote: materially
  # less machinery, and reversible, which matters because the record belongs to
  # a team rather than to whoever clicked the button.
  def soft_delete!(by:)
    raise NotAMemberError, "only a confirmed member can delete this project" unless member?(by)

    update!(deleted_at: Time.current, deleted_by: by)
  end

  def restore!
    update!(deleted_at: nil, deleted_by: nil)
  end

  def semester_range_label
    return nil if start_semester.nil?
    return start_semester.code if end_semester.nil? || end_semester == start_semester

    "#{start_semester.code}–#{end_semester.code}"
  end

  def tech_tags = tags.select { |tag| tag.kind == "tech" }
  def domain_tags = tags.select { |tag| tag.kind == "domain" }

  private

  SEARCH_RELEVANT_COLUMNS = %w[
    title one_liner description type_of status looking_for
    start_semester_id end_semester_id
  ].freeze

  def rebuild_search_document
    return unless previous_changes.keys.intersect?(SEARCH_RELEVANT_COLUMNS) || search_doc.nil?

    Search::DocumentBuilder.new(self).call
  end

  # Keyed to end_semester_id, not end_semester: that is the attribute the form
  # actually posts, and an error on a name the client never sends is an error
  # nobody ever sees.
  def semester_range_runs_forwards
    return if start_semester.nil? || end_semester.nil?
    return if end_semester >= start_semester

    errors.add(:end_semester_id, "cannot be before the start semester")
  end

  def looking_for_entries_are_short
    return if looking_for.all? { |entry| entry.to_s.length <= 60 }

    errors.add(:looking_for, "entries must be 60 characters or fewer")
  end
end
