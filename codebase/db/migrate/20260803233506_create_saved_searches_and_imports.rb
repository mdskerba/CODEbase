# P1-1 and P1-3.
#
# P1-1 is described in the PRD as "the single highest-leverage retention
# addition after P0-7" — it turns a lookup tool into a subscription, which is
# the difference between somewhere you go when you need something and somewhere
# that comes to you.
class CreateSavedSearchesAndImports < ActiveRecord::Migration[8.1]
  def change
    create_table :saved_searches, id: :uuid do |t|
      t.references :person, type: :uuid, null: false, foreign_key: true
      t.string :name, null: false

      # The same shape Search::Filters produces, so a saved search is literally
      # a stored URL — no second query language to keep in sync.
      t.jsonb :query_params, null: false, default: {}

      t.boolean :alert_enabled, null: false, default: true
      t.datetime :last_alerted_at

      # Everything created after this point counts as new for alerting.
      # A timestamp rather than a list of seen ids: it stays a fixed size
      # however long the search has existed.
      t.datetime :alert_watermark, null: false

      t.timestamps

      t.index [ :person_id, :alert_enabled ]
    end

    create_table :import_batches, id: :uuid do |t|
      t.references :created_by, type: :uuid, foreign_key: { to_table: :people }
      t.string :source, null: false             # "csv" | "github"
      t.string :state, null: false, default: "pending"
      t.integer :row_count, null: false, default: 0
      t.integer :created_count, null: false, default: 0
      t.integer :updated_count, null: false, default: 0
      t.integer :failed_count, null: false, default: 0
      t.jsonb :errors_report, null: false, default: []
      t.timestamps
    end

    add_check_constraint :import_batches, "source IN ('csv','github')", name: "import_batches_source_valid"
    add_check_constraint :import_batches,
      "state IN ('pending','completed','failed')", name: "import_batches_state_valid"

    # Makes imports idempotent: re-running the same file updates rather than
    # duplicating. Without it, "import the archive again with three more rows"
    # means 200 duplicate projects.
    add_column :projects, :import_key, :string
    add_index :projects, :import_key, unique: true, where: "import_key IS NOT NULL"
  end
end
