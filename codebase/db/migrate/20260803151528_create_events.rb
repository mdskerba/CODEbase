# §7's leading indicators, instrumented from day one.
#
# PRD Phase 1: "Instrument the leading metrics from day one — retrofitting
# analytics always loses the launch-window data that matters most." The point of
# the kill criteria in §7 is that they are checked at month six against real
# numbers; a decision to shut down or pivot cannot be made on data that was
# never collected.
#
# First-party only. No third-party analytics product, EU-hosted or otherwise:
# each one is another processor in the Art. 30 register and another AVV, for a
# handful of counters this table answers directly.
class CreateEvents < ActiveRecord::Migration[8.1]
  def change
    create_table :events, id: :uuid do |t|
      # Nullable so erasure can anonymise rather than delete: the number of
      # searches in a week is not personal data once detached from a person,
      # and instrumentation must not become a reason to keep someone's record
      # after they have asked for it to go.
      t.references :person, type: :uuid, foreign_key: { on_delete: :nullify }

      t.string :name, null: false
      t.jsonb :properties, null: false, default: {}

      # Groups the events of one visit, so "searches per session" and
      # "contact-relay sends per search session" are answerable at all.
      t.string :session_key

      t.datetime :occurred_at, null: false
      t.datetime :created_at, null: false

      t.index [ :name, :occurred_at ]
      t.index [ :person_id, :occurred_at ]
      t.index :session_key
      t.index :occurred_at
    end
  end
end
