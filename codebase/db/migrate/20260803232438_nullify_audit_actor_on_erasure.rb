# The audit log has to outlive its actors.
#
# With a plain foreign key, an administrator who exercised Art. 17 could not be
# erased at all — the delete would violate the constraint. Worse, "fixing" that
# by cascading would let a moderator erase every record of their own decisions
# simply by deleting their account, which defeats the entire purpose of an
# immutable log.
#
# Nullifying is the right answer: the actor's id goes, the denormalised
# actor_name stays, and the decision remains attributable to a name even after
# the person behind it is gone.
class NullifyAuditActorOnErasure < ActiveRecord::Migration[8.1]
  def change
    remove_foreign_key :admin_audit_events, column: :actor_id
    add_foreign_key :admin_audit_events, :people, column: :actor_id, on_delete: :nullify

    # Same reasoning for reports: a reporter erasing their account must not
    # take the report with them, or a bad actor could file and withdraw at will.
    remove_foreign_key :reports, column: :reporter_id
    add_foreign_key :reports, :people, column: :reporter_id, on_delete: :nullify

    remove_foreign_key :reports, column: :handled_by_id
    add_foreign_key :reports, :people, column: :handled_by_id, on_delete: :nullify
  end
end
