# An investor in the curated database.
#
# The subject of a rating is a FIRM, never a person. That is the whole
# data-protection argument for this feature — see the header of
# CreateInvestorsAndRatings — and it is why `angel` exists as a kind but is not
# rateable: a solo angel is a natural person, and an opinion published about one
# is personal data about someone who never consented and cannot be asked to.
#
# Individual partners may appear in `description` as contact context. They are
# never a row here, and they are never a subject.
class Investor < ApplicationRecord
  RATEABLE_KINDS = %w[fund angel_syndicate accelerator family_office corporate_vc grant].freeze
  KINDS = (RATEABLE_KINDS + %w[angel]).freeze

  KIND_LABELS = {
    "fund" => "Venture fund",
    "angel_syndicate" => "Angel syndicate",
    "accelerator" => "Accelerator",
    "family_office" => "Family office",
    "corporate_vc" => "Corporate VC",
    "grant" => "Grant or public funding",
    "angel" => "Angel investor"
  }.freeze

  STAGES = %w[pre_seed seed series_a series_b growth].freeze

  STAGE_LABELS = {
    "pre_seed" => "Pre-seed",
    "seed" => "Seed",
    "series_a" => "Series A",
    "series_b" => "Series B",
    "growth" => "Growth"
  }.freeze

  STATES = %w[published proposed hidden].freeze

  MAX_ONE_LINER = 140

  enum :kind, KINDS.index_by(&:itself), validate: true, prefix: true
  enum :state, STATES.index_by(&:itself), validate: true, prefix: :state

  belongs_to :hq_city, class_name: "City", optional: true
  belongs_to :merged_into, class_name: "Investor", optional: true
  belongs_to :proposed_by, class_name: "Person", optional: true

  has_many :merged_from, class_name: "Investor", foreign_key: :merged_into_id,
    dependent: :nullify, inverse_of: :merged_into

  has_many :ratings, class_name: "InvestorRating", dependent: :destroy
  has_many :list_entries, class_name: "InvestorListEntry", dependent: :destroy
  has_many :lists, through: :list_entries, source: :investor_list

  # Sector classification reuses the shared vocabulary rather than inventing a
  # second one. A "fintech" investor and a "fintech" project are tagged with the
  # same row, which is what lets the two halves of the directory line up.
  has_many :taggings, as: :taggable, dependent: :destroy
  has_many :tags, through: :taggings

  validates :name, presence: true
  validates :slug, presence: true, uniqueness: true
  validates :one_liner, length: { maximum: MAX_ONE_LINER }
  validates :website, length: { maximum: 500 }
  validate :stages_from_vocabulary
  validate :cheque_range_runs_upwards

  before_validation :assign_slug

  scope :canonical, -> { where(merged_into_id: nil) }
  scope :listed, -> { canonical.where(state: "published") }
  scope :curated, -> { where(curated: true) }
  scope :rateable, -> { where(kind: RATEABLE_KINDS) }
  scope :with_tag, ->(slug) { joins(:tags).where(tags: { slug: slug }) }

  after_commit :rebuild_search_document, on: %i[create update]

  # Computed from `kind` rather than read from the column.
  #
  # The column is maintained by a database trigger and exists only so
  # investor_ratings can point a composite foreign key at it. An in-memory
  # record whose kind has just changed still holds the old boolean, and a
  # `rateable?` that answers from a stale attribute is precisely the bug this
  # design is meant to make impossible.
  def rateable? = RATEABLE_KINDS.include?(kind)

  def self.slugify(input) = Tag.slugify(input)

  # Follows the merge chain, with the same cycle guard as Tag#canonical. Bad
  # merge data should degrade, not hang a request.
  def canonical
    seen = Set.new([ id ])
    investor = self

    while investor.merged_into_id.present?
      break unless seen.add?(investor.merged_into_id)

      investor = investor.merged_into
    end

    investor
  end

  # What a member sees: published by their author, AND that author still
  # permits their ratings to be shown. See InvestorRating#visible_to_members?.
  def visible_ratings = ratings.visible

  # `hidden` covers two very different outcomes, and a member watching their own
  # suggestion needs to be told which one happened. A merged entry is a success —
  # the firm IS in the list, under the surviving name. A hidden entry with no
  # merge behind it was declined.
  def merged? = merged_into_id.present?
  def declined? = state_hidden? && !merged?

  def proposed_by?(person)
    person.present? && proposed_by_id == person.id
  end

  def kind_label = KIND_LABELS.fetch(kind, kind)
  def stage_labels = stages.map { |stage| STAGE_LABELS.fetch(stage, stage) }
  def sector_tags = tags.select { |tag| tag.kind == "domain" }

  def cheque_range_label
    return nil if cheque_min_eur.nil? && cheque_max_eur.nil?
    return "up to #{format_euros(cheque_max_eur)}" if cheque_min_eur.nil?
    return "from #{format_euros(cheque_min_eur)}" if cheque_max_eur.nil?

    "#{format_euros(cheque_min_eur)}–#{format_euros(cheque_max_eur)}"
  end

  # Merging is how the list is kept from fragmenting into "Cherry Ventures",
  # "Cherry" and "cherry ventures gmbh". Ratings move with the merge, because
  # they are about the firm and not about the row.
  #
  # The awkward case is a member who rated BOTH rows without realising they were
  # one firm. Only one can survive — the unique index says one rating per member
  # per investor, and two would double their weight in the average — and the
  # one that moves cannot be theirs, because theirs is already there.
  #
  # The first version simply left the loser behind on the hidden row. That was
  # worse than deleting it: unreachable from any page, uneditable, but still
  # listed in the author's Art. 15 export under a firm name that no longer
  # exists. Dead data a member can see but not manage is not a kindness.
  #
  # So the superseded copy goes, the one the author can still read and edit
  # stays, and the count is returned so the caller can put it in the audit log.
  def merge_into!(other)
    raise ArgumentError, "cannot merge an investor into itself" if other.id == id
    raise ArgumentError, "cannot merge into a merged investor" if other.merged_into_id.present?

    transaction do
      superseded = ratings.where(author_id: other.ratings.select(:author_id))
      superseded_count = superseded.count
      superseded.destroy_all

      ratings.update_all(investor_id: other.id)
      update!(merged_into: other, state: "hidden")

      superseded_count
    end
  end

  private

  # `kind` and `stages` are absent because the search document no longer carries
  # them — see Search::DocumentBuilder#build_investor. Changing an investor's
  # stage is a change to how it is filtered, not to how it is found.
  SEARCH_RELEVANT_COLUMNS = %w[
    name one_liner description country hq_city_id
  ].freeze

  def rebuild_search_document
    return unless previous_changes.keys.intersect?(SEARCH_RELEVANT_COLUMNS) || search_doc.nil?

    Search::DocumentBuilder.new(self).call
  end

  def assign_slug
    self.slug = self.class.slugify(slug.presence || name)
  end

  def stages_from_vocabulary
    invalid = stages - STAGES
    return if invalid.empty?

    errors.add(:stages, "contains unknown values: #{invalid.join(', ')}")
  end

  def cheque_range_runs_upwards
    return if cheque_min_eur.nil? || cheque_max_eur.nil?
    return if cheque_max_eur >= cheque_min_eur

    errors.add(:cheque_max_eur, "cannot be below the minimum cheque")
  end

  def format_euros(amount)
    return nil if amount.nil?
    return "€#{(amount / 1_000_000.0).round(1).to_s.delete_suffix('.0')}m" if amount >= 1_000_000
    return "€#{amount / 1_000}k" if amount >= 1_000

    "€#{amount}"
  end
end
