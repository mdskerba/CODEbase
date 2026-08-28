# Makes "consent withdrawn means the ratings are gone" structural rather than
# a rule each write path has to remember.
#
# The first version withdrew each rating by flipping its state when consent was
# revoked. That put the fact in the wrong place. State is what the AUTHOR meant
# to happen to one rating; consent is what they permit to happen to all of them.
# Storing the second inside the first made the two indistinguishable, and left
# two ways to undo a withdrawal without re-consenting: the member's own
# "Restore it" button, and a moderator unhiding an entry.
#
# So this mirrors `directory_listed` exactly, including the reasoning recorded
# on that column: a denormalised boolean maintained whenever consent changes,
# rather than a subquery on every read. Removal stays immediate, re-granting is
# symmetric, and a rating an author withdrew by hand stays withdrawn when they
# turn the purpose back on — which flipping the state could not express.
class AddInvestorRatingsListedToPeople < ActiveRecord::Migration[8.1]
  def up
    add_column :people, :investor_ratings_listed, :boolean, null: false, default: false
    add_index :people, :investor_ratings_listed

    # Backfill from the consent records, which are the source of truth. The
    # latest row per person per purpose is the current state — the same rule
    # Consent.granted? applies.
    execute <<~SQL
      UPDATE people SET investor_ratings_listed = true
      WHERE id IN (
        SELECT DISTINCT ON (person_id) person_id
        FROM consents
        WHERE purpose = 'investor_ratings'
        ORDER BY person_id, recorded_at DESC, created_at DESC
      ) AND id IN (
        SELECT person_id FROM consents c1
        WHERE purpose = 'investor_ratings' AND granted = true
          AND recorded_at = (
            SELECT MAX(recorded_at) FROM consents c2
            WHERE c2.person_id = c1.person_id AND c2.purpose = 'investor_ratings'
          )
      )
    SQL

    # Ratings withdrawn by the old consent-revocation path are indistinguishable
    # from ones the author withdrew deliberately, so they are left alone. Their
    # authors' flags are now correct, and any rating they want back they can
    # restore themselves.
  end

  def down
    remove_column :people, :investor_ratings_listed
  end
end
