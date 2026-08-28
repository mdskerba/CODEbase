# One founder's account of one dealing with one firm.
#
# Two properties carry the design:
#
# 1. It is ATTRIBUTED. `author_id` is NOT NULL and the author's name is shown to
#    every member who reads the rating. Accountability does more to keep this
#    from becoming a grudge board than any moderation queue would, and it lets a
#    reader weigh the source — which "3.2 stars from 4 anonymous accounts"
#    never does.
#
# 2. It requires a stated INTERACTION. A rating with nothing behind it is an
#    opinion about a stranger. Making the founder say what actually happened,
#    and when, is what makes the entry worth reading and what makes it
#    defensible if the firm ever objects.
#
# The free-text `body` is where the residual privacy risk lives: a rating about
# a firm that names the partner who ghosted them is personal data about that
# partner, whatever the schema says. There is no column type that fixes this —
# it is handled by the guidance in the compose form, the report route, and a
# moderator's ability to hide an entry with a logged reason.
class InvestorRating < ApplicationRecord
  INTERACTION_KINDS = %w[pitched raised passed term_sheet_withdrawn advised intro_only].freeze

  INTERACTION_LABELS = {
    "pitched" => "Pitched them",
    "raised" => "Raised from them",
    "passed" => "They passed",
    "term_sheet_withdrawn" => "Term sheet withdrawn",
    "advised" => "They advised us without investing",
    "intro_only" => "Intro conversation only"
  }.freeze

  STATES = %w[published withdrawn hidden_by_moderator].freeze

  # `overall` is required; the rest are optional, because a founder who only
  # wants to say "they were slow to reply" should not have to invent a score for
  # terms they never saw.
  OPTIONAL_AXES = %w[responsiveness process_clarity terms_fairness helpfulness_after].freeze
  AXES = ([ "overall" ] + OPTIONAL_AXES).freeze

  AXIS_LABELS = {
    "overall" => "Overall",
    "responsiveness" => "Responsiveness",
    "process_clarity" => "Clarity of process",
    "terms_fairness" => "Fairness of terms",
    "helpfulness_after" => "Helpfulness after the cheque"
  }.freeze

  # The same ceiling as a profile bio and a moderation report. There is no
  # reason for this one to be the outlier.
  MAX_BODY = 2000

  enum :interaction_kind, INTERACTION_KINDS.index_by(&:itself), validate: true, prefix: :interaction
  enum :state, STATES.index_by(&:itself), validate: true, prefix: :state

  belongs_to :investor
  belongs_to :author, class_name: "Person"

  # Which startup this was about. Optional, and the only link between the
  # reputation system and the project archive.
  belongs_to :project, optional: true

  validates :overall, presence: true, inclusion: { in: 1..5 }
  validates :interaction_at, presence: true
  validates :body, length: { maximum: MAX_BODY }
  validates :author_id, uniqueness: { scope: :investor_id,
    message: "has already rated this investor" }

  validate :optional_axes_in_range
  validate :interaction_is_not_in_the_future
  validate :subject_is_not_a_natural_person

  # `published` is the AUTHOR's intent for this one rating. `visible` is what a
  # member actually sees, which additionally requires that the author currently
  # permits their ratings to be published at all.
  #
  # Two conditions rather than one because they answer different questions and
  # are undone by different people. Anything showing ratings to members wants
  # `visible`; only moderation tooling and the author's own view want
  # `published`.
  scope :published, -> { where(state: "published") }
  scope :visible, -> { published.joins(:author).where(people: { investor_ratings_listed: true }) }
  scope :newest_first, -> { order(interaction_at: :desc, created_at: :desc) }

  def interaction_label = INTERACTION_LABELS.fetch(interaction_kind, interaction_kind)

  # Month and year only. A full date plus an attributed author plus a named firm
  # is enough to identify the other side of the table on a campus this size, and
  # the day of the month carries no information anyone is reading for.
  def interaction_period = interaction_at&.strftime("%B %Y")

  def axis_scores
    AXES.filter_map do |axis|
      value = public_send(axis)
      next if value.nil?

      { axis: axis, label: AXIS_LABELS.fetch(axis), value: value }
    end
  end

  # The author's consent is checked here rather than at each write path. A guard
  # on "publish" would have to be repeated on every action that can set the
  # state — the member's restore, a moderator's unhide, any future one — and the
  # one that got forgotten would be a silent republication without consent.
  def visible_to_members?
    state_published? && author&.investor_ratings_listed? == true
  end

  def editable_by?(person)
    return false if person.nil?

    author_id == person.id && !state_hidden_by_moderator?
  end

  private

  def optional_axes_in_range
    OPTIONAL_AXES.each do |axis|
      value = public_send(axis)
      next if value.nil? || (1..5).cover?(value)

      errors.add(axis, "must be between 1 and 5")
    end
  end

  # A rating dated next March describes something that has not happened.
  def interaction_is_not_in_the_future
    return if interaction_at.nil? || interaction_at <= Date.current

    errors.add(:interaction_at, "cannot be in the future")
  end

  # The database refuses this through the composite foreign key on
  # (investor_id, investor_rateable). This exists so the refusal arrives as a
  # form error rather than as a PG::ForeignKeyViolation.
  def subject_is_not_a_natural_person
    return if investor.nil? || investor.rateable?

    errors.add(:investor, "cannot be rated: #{investor.kind_label.downcase}s are individual people, not firms")
  end
end
