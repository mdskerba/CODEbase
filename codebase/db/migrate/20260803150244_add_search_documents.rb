# P0-4 AC 6: "Results respect per-field visibility settings — a hidden field is
# neither displayed nor searchable by other users."
#
# That last clause is the hard part. A single tsvector cannot be
# viewer-dependent: if a member's bio is in the index, anyone whose query
# matches that bio finds them, whatever the presenter does afterwards. Hiding a
# field at render time while leaving it searchable still leaks it — the result
# set is itself the disclosure.
#
# So people carry TWO documents, rebuilt on every save:
#
#   search_doc_public  — only fields whose visibility is all_members
#   search_doc_alumni  — fields visible to all_members OR alumni_only
#
# A field set to "hidden" lands in neither, and is therefore genuinely
# unfindable. A student viewer queries the _public column; an alumnus queries
# _alumni. Owners bypass both.
#
# Projects need only one document: their visibility is record-level (P0-3), so
# it is enforced with a WHERE clause rather than by partitioning the index.
class AddSearchDocuments < ActiveRecord::Migration[8.1]
  def change
    change_table :people, bulk: true do |t|
      t.tsvector :search_doc_public
      t.tsvector :search_doc_alumni

      # Plain-text twins of the same partitions. pg_trgm operates on text, not
      # on tsvector, and it is what delivers "typo-tolerant on names and tags"
      # (AC 3) without shipping a spelling dictionary.
      t.text :search_text_public
      t.text :search_text_alumni
    end

    add_index :people, :search_doc_public, using: :gin
    add_index :people, :search_doc_alumni, using: :gin
    add_index :people, :search_text_public, using: :gin, opclass: :gin_trgm_ops,
      name: "index_people_on_search_text_public_trgm"
    add_index :people, :search_text_alumni, using: :gin, opclass: :gin_trgm_ops,
      name: "index_people_on_search_text_alumni_trgm"

    change_table :projects, bulk: true do |t|
      t.tsvector :search_doc
      t.text :search_text
    end

    add_index :projects, :search_doc, using: :gin
    add_index :projects, :search_text, using: :gin, opclass: :gin_trgm_ops,
      name: "index_projects_on_search_text_trgm"

    # Facet filters hit these constantly; the text match is only half the plan.
    add_index :people, :status
  end
end
