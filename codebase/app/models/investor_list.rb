# A curated collection — "Berlin pre-seed, writes first cheques", "Deep tech in
# DACH".
#
# The database answers "which investors exist". A list answers "where would I
# start", which is the question a founder raising for the first time actually
# has, and which a filter UI answers badly because it presumes you already know
# what to filter for.
#
# Admin-curated on purpose. A member-created list would be a second thing to
# moderate for no benefit the tag facets do not already give.
class InvestorList < ApplicationRecord
  STATES = %w[published draft].freeze

  enum :state, STATES.index_by(&:itself), validate: true, prefix: :state

  belongs_to :curated_by, class_name: "Person", optional: true

  has_many :entries, -> { order(:position) }, class_name: "InvestorListEntry",
    dependent: :destroy, inverse_of: :investor_list
  has_many :investors, through: :entries

  validates :title, presence: true
  validates :slug, presence: true, uniqueness: true

  before_validation :assign_slug

  scope :listed, -> { where(state: "published") }

  def self.slugify(input) = Tag.slugify(input)

  # Appends unless already present, so a curator adding the same firm twice is a
  # no-op rather than a constraint violation.
  def add!(investor, note: nil)
    entries.find_or_create_by!(investor: investor) do |entry|
      entry.position = (entries.maximum(:position) || -1) + 1
      entry.note = note
    end
  end

  private

  def assign_slug
    self.slug = self.class.slugify(slug.presence || title)
  end
end
