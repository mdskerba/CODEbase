# Polymorphic on purpose: people and projects today, forum posts later (P2-1).
class Tagging < ApplicationRecord
  belongs_to :tag
  belongs_to :taggable, polymorphic: true

  validates :tag_id, uniqueness: { scope: [ :taggable_type, :taggable_id ] }

  # Always store against the canonical tag. If a tag is merged after the fact,
  # the merge job rewrites existing rows; this covers everything written after.
  before_validation :resolve_canonical_tag

  # Skills, tech and domain tags are indexed on the taggable, so adding or
  # removing one has to rebuild that record's search documents. Without this
  # the tag shows on the profile but never turns up in a search for it.
  after_commit :rebuild_taggable_search_documents, on: %i[create destroy]

  private

  def resolve_canonical_tag
    self.tag = tag.canonical if tag.present?
  end

  def rebuild_taggable_search_documents
    subject = taggable
    return if subject.nil? || subject.destroyed?
    return unless subject.class.reflect_on_association(:taggings)
    return unless subject.persisted?

    Search::DocumentBuilder.new(subject.reload).call
  rescue ActiveRecord::RecordNotFound
    # The taggable was deleted in the same transaction; nothing to reindex.
    nil
  end
end
