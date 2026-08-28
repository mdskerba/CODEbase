# Tags are a first-class shared entity rather than a string column on profiles.
# The forum (P2-1) will hang off this same vocabulary, and OQ-5's answer — curate
# a small seed, allow free text, merge periodically — needs somewhere to record
# the merges. `merged_into` is that record.
class Tag < ApplicationRecord
  KINDS = %w[skill tech domain].freeze

  # Punctuation that genuinely distinguishes technology names and must survive
  # slugging: Node.js, C++, C#, .NET, F#.
  MEANINGFUL_PUNCTUATION = "+#._"

  enum :kind, KINDS.index_by(&:itself), validate: true

  belongs_to :merged_into, class_name: "Tag", optional: true
  has_many :merged_from, class_name: "Tag", foreign_key: :merged_into_id, dependent: :nullify,
    inverse_of: :merged_into

  has_many :taggings, dependent: :destroy
  has_many :people, through: :taggings, source: :taggable, source_type: "Person"
  has_many :projects, through: :taggings, source: :taggable, source_type: "Project"

  # Investors reuse this vocabulary rather than carrying a sector list of their
  # own. A "fintech" investor and a "fintech" project point at the same row,
  # which is what lets the two halves of the directory line up — and what means
  # a merge fixes both at once.
  has_many :investors, through: :taggings, source: :taggable, source_type: "Investor"

  validates :label, presence: true
  validates :slug, presence: true, uniqueness: { scope: :kind }

  scope :curated, -> { where(curated: true) }
  scope :canonical, -> { where(merged_into_id: nil) }

  before_validation :assign_slug

  # Case, accents and spacing are all noise. "React", "react" and " REACT "
  # are one tag; keeping them apart is the most common way a directory's tag
  # list rots into uselessness. (P0-2 AC 4.)
  def self.slugify(input)
    text = input.to_s.unicode_normalize(:nfkd).encode("ASCII", replace: "", invalid: :replace, undef: :replace)
    text = text.downcase.strip
    text = text.gsub(/[^a-z0-9#{Regexp.escape(MEANINGFUL_PUNCTUATION)}\s-]/, "")
    text = text.gsub(/[\s-]+/, "-")
    text = text.gsub(/\A[-.]+|[-.]+\z/, "") # trim separators, but keep ".net" readable below

    # ".NET" slugs to ".net": a leading dot is meaningful, so restore it.
    text = ".#{text}" if input.to_s.strip.start_with?(".") && !text.start_with?(".")

    text.presence
  end

  # The single entry point for turning user input into a tag. Always returns the
  # canonical tag, so a label that was merged away never fragments search.
  def self.normalize_and_find_or_create(label, kind:)
    slug = slugify(label)
    return nil if slug.blank?

    existing = find_by(kind: kind, slug: slug)
    return existing.canonical if existing

    create!(kind: kind, slug: slug, label: label.to_s.strip, curated: false)
  rescue ActiveRecord::RecordNotUnique
    # Two requests created the same free tag at once; the loser just reads it.
    find_by(kind: kind, slug: slug)&.canonical
  end

  # Follows the merge chain. Guards against a cycle in the data rather than
  # spinning forever — bad merge data should degrade, not hang a request.
  def canonical
    seen = Set.new([ id ])
    tag = self

    while tag.merged_into_id.present?
      break unless seen.add?(tag.merged_into_id)

      tag = tag.merged_into
    end

    tag
  end

  def to_s = label

  private

  def assign_slug
    self.slug = self.class.slugify(slug.presence || label)
  end
end
