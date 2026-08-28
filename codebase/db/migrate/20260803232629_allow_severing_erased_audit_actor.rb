# Two correct rules collided, and this reconciles them.
#
#   * The audit log must be immutable (P0-10 AC 4).
#   * An administrator must be able to erase their own account (Art. 17), which
#     nullifies actor_id — and that is an UPDATE.
#
# The blunt trigger rejected the second, making erasure impossible for anyone
# who had ever moderated anything. Dropping the trigger, or cascading the
# delete instead, would each let a moderator destroy the record of their own
# decisions.
#
# So the rule is refined rather than relaxed: the log's CONTENT is immutable,
# and the only permitted change is severing the pointer to a person who no
# longer exists. actor_name is denormalised and untouched, so the decision stays
# attributable to a name — which is what accountability actually requires.
class AllowSeveringErasedAuditActor < ActiveRecord::Migration[8.1]
  def up
    execute <<~SQL
      CREATE OR REPLACE FUNCTION admin_audit_events_are_immutable() RETURNS trigger AS $$
      BEGIN
        IF TG_OP = 'UPDATE'
           AND OLD.actor_id IS NOT NULL
           AND NEW.actor_id IS NULL
           AND NEW.actor_name   =                    OLD.actor_name
           AND NEW.action       =                    OLD.action
           AND NEW.created_at   =                    OLD.created_at
           AND NEW.metadata     =                    OLD.metadata
           AND NEW.reason       IS NOT DISTINCT FROM OLD.reason
           AND NEW.target_type  IS NOT DISTINCT FROM OLD.target_type
           AND NEW.target_id    IS NOT DISTINCT FROM OLD.target_id
           AND NEW.target_label IS NOT DISTINCT FROM OLD.target_label
        THEN
          RETURN NEW;
        END IF;

        RAISE EXCEPTION
          'admin_audit_events is append-only: % on id % is not permitted',
          TG_OP, OLD.id;
      END;
      $$ LANGUAGE plpgsql;
    SQL
  end

  def down
    execute <<~SQL
      CREATE OR REPLACE FUNCTION admin_audit_events_are_immutable() RETURNS trigger AS $$
      BEGIN
        RAISE EXCEPTION
          'admin_audit_events is append-only: % on id % is not permitted',
          TG_OP, OLD.id;
      END;
      $$ LANGUAGE plpgsql;
    SQL
  end
end
