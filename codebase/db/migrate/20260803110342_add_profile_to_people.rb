# P0-2, the person profile.
#
# NOTE ON REQUIREDNESS. P0-2's table marks headline, programme and cohort as
# required, while P0-5 AC 5 requires that "a user who skips onboarding entirely
# still has a valid, searchable minimum profile". Those cannot both hold if the
# columns are NOT NULL. Resolution: only full_name and status are enforced here.
# The others are strongly prompted, feed the completeness score, and demote a
# profile in search ranking when absent — so the PRD's actual intent (a headline
# is what makes a directory feel alive rather than archival) is enforced through
# ranking rather than through a constraint that would contradict P0-5.
class AddProfileToPeople < ActiveRecord::Migration[8.1]
  def change
    change_table :people, bulk: true do |t|
      t.string :pronouns                       # Art. 9: optional free text, never enumerated
      t.string :programme                      # se | ddi | bme | msc_tm
      t.references :cohort, type: :uuid, foreign_key: { to_table: :semesters }
      t.references :graduation_semester, type: :uuid, foreign_key: { to_table: :semesters }

      # Story 14: a student who left without graduating must be able to keep
      # their status off the profile entirely.
      t.string :status_source, null: false, default: "self_declared"
      t.boolean :status_hidden, null: false, default: false

      t.string :headline, limit: 120
      t.text :bio
      t.references :city, type: :uuid, foreign_key: true
      t.string :country

      t.string :current_role_title
      t.string :current_role_org
      t.string :current_role_org_url
      t.date :current_role_since

      # Free text, capped at 5 by the model. Deliberately NOT the tag
      # vocabulary: skills are what you know, can_help_with is what you are
      # willing to be interrupted about, and conflating them is what makes
      # directory search results unactionable.
      t.string :can_help_with, array: true, null: false, default: []
      t.string :looking_for, array: true, null: false, default: []

      t.jsonb :links, null: false, default: {}

      # Used only by the contact relay (P0-6). Never rendered, never serialised.
      t.string :contact_email

      # field name => "all_members" | "alumni_only" | "hidden"
      t.jsonb :field_visibility, null: false, default: {}

      t.datetime :freshness_confirmed_at
      t.datetime :freshness_prompted_at
      t.datetime :graduation_prompt_shown_at

      # Marks synthetic seed content so it can never be mistaken for a real
      # member, and so `db:demo:purge` can find it.
      t.boolean :demo_record, null: false, default: false
    end

    add_check_constraint :people,
      "programme IS NULL OR programme IN ('se','ddi','bme','msc_tm')",
      name: "people_programme_valid"

    add_check_constraint :people,
      "status_source IN ('self_declared','enrolment_record')",
      name: "people_status_source_valid"

    add_check_constraint :people,
      "cardinality(can_help_with) <= 5",
      name: "people_can_help_with_max_five"

    add_index :people, :programme
    add_index :people, :demo_record, where: "demo_record"
    add_index :people, :can_help_with, using: :gin
    add_index :people, :looking_for, using: :gin
  end
end
