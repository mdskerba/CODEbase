# Search (P0-4) is built directly on Postgres rather than on a search service:
# one less processor in the Art. 30 register, and no personal data leaving the
# database. These two extensions are what make that possible.
#
#   pg_trgm  — trigram similarity, which gives "typo-tolerant on names and tags
#              (edit distance 1 minimum)" without shipping a spelling dictionary.
#   unaccent — so "Muller" matches "Müller" and tag slugs normalise consistently.
class EnableSearchExtensions < ActiveRecord::Migration[8.1]
  def change
    enable_extension "pg_trgm"
    enable_extension "unaccent"
  end
end
