# P0-9 and P0-10.
class CreateModerationAndPrivacy < ActiveRecord::Migration[8.1]
  def change
    # P0-9 AC 2: "withdrawing directory consent removes the profile from search
    # within 60 seconds."
    #
    # Denormalised onto people and maintained whenever consent changes, rather
    # than joined from consents on every query. A subquery per search would cost
    # more than it is worth, and this way removal is immediate rather than
    # merely within a minute.
    add_column :people, :directory_listed, :boolean, null: false, default: true
    add_index :people, :directory_listed

    create_table :reports, id: :uuid do |t|
      t.references :reporter, type: :uuid, foreign_key: { to_table: :people }
      t.references :reportable, type: :uuid, polymorphic: true, null: false
      t.string :reason, null: false
      t.text :details
      t.string :state, null: false, default: "open"
      t.references :handled_by, type: :uuid, foreign_key: { to_table: :people }
      t.datetime :handled_at
      t.text :resolution
      t.timestamps

      t.index :state
    end

    add_check_constraint :reports,
      "reason IN ('inaccurate','impersonation','abusive','spam','not_a_member','other')",
      name: "reports_reason_valid"
    add_check_constraint :reports,
      "state IN ('open','actioned','dismissed')",
      name: "reports_state_valid"

    # P0-10 AC 4: "All administrator actions are logged immutably with actor,
    # timestamp, and reason."
    #
    # Immutable means immutable — no UPDATE and no DELETE, enforced by a
    # trigger. Unlike consents (where Art. 17 has to be able to remove a
    # person's own records), this log records what an ADMINISTRATOR did. It is
    # what makes moderation accountable, and a moderator able to erase their own
    # actions would defeat the entire point.
    create_table :admin_audit_events, id: :uuid do |t|
      t.references :actor, type: :uuid, foreign_key: { to_table: :people }
      t.string :actor_name, null: false          # denormalised: outlives the actor
      t.string :action, null: false
      t.string :target_type
      t.uuid :target_id
      t.string :target_label
      t.text :reason
      t.jsonb :metadata, null: false, default: {}
      t.datetime :created_at, null: false

      t.index :created_at
      t.index [ :target_type, :target_id ]
    end

    create_table :data_exports, id: :uuid do |t|
      t.references :person, type: :uuid, null: false, foreign_key: true
      t.string :state, null: false, default: "pending"
      t.datetime :requested_at, null: false
      t.datetime :completed_at
      t.datetime :expires_at
      t.timestamps

      t.index [ :person_id, :requested_at ]
    end

    create_table :deletion_requests, id: :uuid do |t|
      t.references :person, type: :uuid, null: false, foreign_key: true
      t.string :confirmation_token, null: false
      t.datetime :requested_at, null: false
      t.datetime :confirmed_at
      t.datetime :executed_at
      t.datetime :created_at, null: false

      t.index :confirmation_token, unique: true
    end

    # P0-9 retention: no login for 36 months triggers a re-consent prompt; no
    # response within 90 days triggers deletion.
    change_table :people, bulk: true do |t|
      t.datetime :last_seen_at
      t.datetime :reconsent_prompted_at
    end

    add_index :people, :last_seen_at

    reversible do |direction|
      direction.up do
        execute <<~SQL
          CREATE OR REPLACE FUNCTION admin_audit_events_are_immutable() RETURNS trigger AS $$
          BEGIN
            RAISE EXCEPTION
              'admin_audit_events is append-only: % on id % is not permitted',
              TG_OP, OLD.id;
          END;
          $$ LANGUAGE plpgsql;

          CREATE TRIGGER admin_audit_events_no_change
            BEFORE UPDATE OR DELETE ON admin_audit_events
            FOR EACH ROW EXECUTE FUNCTION admin_audit_events_are_immutable();
        SQL
      end

      direction.down do
        execute <<~SQL
          DROP TRIGGER IF EXISTS admin_audit_events_no_change ON admin_audit_events;
          DROP FUNCTION IF EXISTS admin_audit_events_are_immutable();
        SQL
      end
    end
  end
end
