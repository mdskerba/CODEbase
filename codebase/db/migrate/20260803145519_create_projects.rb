# P0-3, the project archive.
#
# The PRD's own §2.2 argues this is the differentiating half of the product:
# "several years of student project work is scattered across dormant
# repositories and personal drives, so every cohort re-solves problems the
# university has already solved." The people half is partly solved by Slack and
# hallway proximity; this half is not solved at all.
#
# Which is why the schema is built so a project OUTLIVES its members. Deleting a
# person anonymises their membership rather than cascading, and a project whose
# members have all left stays visible and attributed. Orphaning must not delete —
# that is the entire archive value.
class CreateProjects < ActiveRecord::Migration[8.1]
  def change
    create_table :projects, id: :uuid do |t|
      t.string :title, null: false
      t.string :one_liner, null: false, limit: 140
      t.text :description
      t.string :type_of, null: false          # `type` is reserved by Rails STI
      t.references :start_semester, type: :uuid, foreign_key: { to_table: :semesters }
      t.references :end_semester, type: :uuid, foreign_key: { to_table: :semesters }
      t.string :status, null: false, default: "active"
      t.string :visibility, null: false, default: "all_members"
      t.jsonb :links, null: false, default: {}
      t.string :looking_for, array: true, null: false, default: []

      t.references :created_by, type: :uuid, foreign_key: { to_table: :people }

      # Soft delete only (AC 5). A project is shared work — one member must not
      # be able to erase the record of what a team built.
      t.datetime :deleted_at
      t.references :deleted_by, type: :uuid, foreign_key: { to_table: :people }

      t.datetime :freshness_confirmed_at
      t.boolean :demo_record, null: false, default: false

      t.timestamps

      t.index :status
      t.index :type_of
      t.index :visibility
      t.index :deleted_at
      t.index :looking_for, using: :gin
    end

    add_check_constraint :projects,
      "type_of IN ('study_project','startup','thesis','client_work','hackathon','side_project')",
      name: "projects_type_valid"

    add_check_constraint :projects,
      "status IN ('active','shipped','dormant','archived')",
      name: "projects_status_valid"

    add_check_constraint :projects,
      "visibility IN ('all_members','alumni_only','private')",
      name: "projects_visibility_valid"

    create_table :project_memberships, id: :uuid do |t|
      t.references :project, type: :uuid, null: false, foreign_key: true

      # Nullable on purpose: erasure sets this to NULL and keeps the row, so the
      # project still shows "Former member" in the credit list rather than
      # silently losing a collaborator (P0-9 erasure semantics).
      t.references :person, type: :uuid, foreign_key: true
      t.string :anonymised_label

      t.string :role
      t.string :state, null: false, default: "pending"
      t.references :invited_by, type: :uuid, foreign_key: { to_table: :people }
      t.datetime :responded_at
      t.timestamps

      t.index [ :project_id, :person_id ], unique: true, where: "person_id IS NOT NULL"
      t.index :state
    end

    add_check_constraint :project_memberships,
      "state IN ('pending','confirmed','declined')",
      name: "project_memberships_state_valid"

    # Either a real person or an anonymised placeholder — never neither, or the
    # credit list would show a blank row.
    add_check_constraint :project_memberships,
      "person_id IS NOT NULL OR anonymised_label IS NOT NULL",
      name: "project_memberships_have_a_subject"
  end
end
