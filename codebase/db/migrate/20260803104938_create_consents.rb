# P0-9: "Legal basis: consent (Art. 6(1)(a)), granular and per-purpose, not a
# single blanket checkbox."
#
# The table is append-only against UPDATE. A consent record is evidence of what
# someone agreed to and when; rewriting a row in place would destroy exactly the
# history a supervisory authority would ask to see. Withdrawal is a new row with
# granted = false, never an UPDATE. A trigger enforces that, because a comment
# does not survive contact with a future migration.
#
# DELETE is deliberately NOT blocked. Consent records are themselves personal
# data, so Art. 17 erasure has to be able to remove them; a trigger that made
# the table truly immutable would make erasure impossible, which is a worse
# failure than the one it prevents. Deletion only ever happens through
# Privacy::Eraser, which writes its own entry to the immutable admin audit log.
class CreateConsents < ActiveRecord::Migration[8.1]
  def change
    create_table :consents, id: :uuid do |t|
      t.references :person, type: :uuid, null: false, foreign_key: true
      t.string :purpose, null: false
      t.boolean :granted, null: false
      t.string :policy_version, null: false
      t.datetime :recorded_at, null: false
      t.string :ip
      t.string :user_agent
      t.datetime :created_at, null: false

      t.index [ :person_id, :purpose, :recorded_at ]
    end

    add_check_constraint :consents,
      "purpose IN ('directory_profile','contact_relay','digest_email')",
      name: "consents_purpose_valid"

    reversible do |direction|
      direction.up do
        execute <<~SQL
          CREATE OR REPLACE FUNCTION consents_are_append_only() RETURNS trigger AS $$
          BEGIN
            RAISE EXCEPTION
              'consents is append-only: record a new row (granted = false) instead of updating id %',
              OLD.id;
          END;
          $$ LANGUAGE plpgsql;

          CREATE TRIGGER consents_no_update
            BEFORE UPDATE ON consents
            FOR EACH ROW EXECUTE FUNCTION consents_are_append_only();
        SQL
      end

      direction.down do
        execute <<~SQL
          DROP TRIGGER IF EXISTS consents_no_update ON consents;
          DROP FUNCTION IF EXISTS consents_are_append_only();
        SQL
      end
    end
  end
end
