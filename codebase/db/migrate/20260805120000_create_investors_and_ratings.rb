# Investor lists and investor ratings.
#
# The archive argument from CreateProjects applies again, in a costlier form.
# Each founder learns which funds actually write a pre-seed cheque, which
# partner stops replying after the second meeting, and which term sheet came
# with a surprise — and that knowledge leaves with them at graduation.
#
# THE LOAD-BEARING DECISION IS IN THE `rateable` COLUMN.
#
# A rating is an opinion about its subject. When the subject is a natural
# person, that opinion is personal data about someone who is not a member, has
# not consented, and cannot be asked to — which puts the whole processing
# outside the app's only legal basis (consent, Art. 6(1)(a)) and lands it
# squarely on the Berlin authority's list of rating portals needing a DPIA.
#
# When the subject is a FIRM, none of that applies: a legal person is outside
# the GDPR's scope entirely. So firms are rateable and natural persons are not,
# and because that is the entire data-protection argument for the feature, it is
# enforced by the schema rather than by a controller. See the composite foreign
# key on investor_ratings below — a rating against a solo angel cannot be
# written, whatever the application layer believes.
class CreateInvestorsAndRatings < ActiveRecord::Migration[8.1]
  # Everything except `angel`. A solo angel is one person; a syndicate, fund,
  # accelerator, family office, corporate arm or grant body is an organisation.
  RATEABLE_KINDS = %w[fund angel_syndicate accelerator family_office corporate_vc grant].freeze
  KINDS = (RATEABLE_KINDS + %w[angel]).freeze

  INTERACTION_KINDS = %w[pitched raised passed term_sheet_withdrawn advised intro_only].freeze
  AXES = %w[overall responsiveness process_clarity terms_fairness helpfulness_after].freeze

  def change
    create_table :investors, id: :uuid do |t|
      t.string :name, null: false
      t.string :slug, null: false
      t.string :kind, null: false

      # Derived from `kind` and maintained by a trigger, not by the model. It
      # exists as a stored column solely so investor_ratings can point a foreign
      # key at it — see the composite key below.
      t.boolean :rateable, null: false, default: true

      t.string :one_liner, limit: 140
      t.text :description
      t.string :website

      t.references :hq_city, type: :uuid, foreign_key: { to_table: :cities }
      t.string :country

      # Mirrors projects.looking_for: a small controlled vocabulary in an array
      # column with a GIN index, rather than a join table nobody wants.
      t.string :stages, array: true, null: false, default: []

      t.integer :cheque_min_eur
      t.integer :cheque_max_eur

      t.string :state, null: false, default: "published"

      # Mirrors Tag#curated. A seeded entry is curated; one a member proposed is
      # not, and the two are offered differently in the picker.
      t.boolean :curated, null: false, default: false

      # Mirrors Tag#merged_into, for the same reason and with the same cycle
      # guard in the model. An investor list rots exactly as a tag list does:
      # "Cherry Ventures", "Cherry", "cherry ventures gmbh".
      t.references :merged_into, type: :uuid, foreign_key: { to_table: :investors }

      t.references :proposed_by, type: :uuid, foreign_key: { to_table: :people }

      t.tsvector :search_doc
      t.text :search_text

      t.boolean :demo_record, null: false, default: false
      t.timestamps

      t.index :slug, unique: true
      t.index :kind
      t.index :state
      t.index :stages, using: :gin
      t.index :search_doc, using: :gin
    end

    add_index :investors, :search_text, using: :gin, opclass: :gin_trgm_ops,
      name: "index_investors_on_search_text_trgm"

    add_check_constraint :investors,
      "kind IN (#{quoted_list(KINDS)})", name: "investors_kind_valid"

    add_check_constraint :investors,
      "state IN ('published','proposed','hidden')", name: "investors_state_valid"

    add_check_constraint :investors,
      "cheque_min_eur IS NULL OR cheque_max_eur IS NULL OR cheque_max_eur >= cheque_min_eur",
      name: "investors_cheque_range_runs_upwards"

    # `rateable` must agree with `kind`. Belt to the trigger's braces: the
    # trigger sets it, and this refuses to store a row where someone has set it
    # by hand to something the kind does not support.
    add_check_constraint :investors,
      "rateable = (kind IN (#{quoted_list(RATEABLE_KINDS)}))",
      name: "investors_rateable_matches_kind"

    # The target of the composite foreign key below. Postgres requires a unique
    # constraint on the referenced columns; `id` alone is already unique, so
    # this costs an index and buys the guarantee.
    add_index :investors, [ :id, :rateable ], unique: true

    create_table :investor_ratings, id: :uuid do |t|
      t.references :investor, type: :uuid, null: false, foreign_key: true

      # NOT NULL, unlike project_memberships.person_id. Ratings are attributed,
      # and erasure DELETES them rather than anonymising them — see
      # Privacy::Eraser for why this diverges from the project rule.
      t.references :author, type: :uuid, null: false, foreign_key: { to_table: :people }

      # Always true, and pointed at investors.rateable by the composite key.
      # This is what makes "you cannot rate a natural person" a property of the
      # database rather than a promise made by a controller.
      t.boolean :investor_rateable, null: false, default: true

      # A rating with no interaction behind it is an opinion about a stranger.
      # Requiring the founder to say what actually happened is what makes the
      # signal worth reading, and it is the strongest ground to stand on if an
      # entry is ever challenged.
      t.string :interaction_kind, null: false
      t.date :interaction_at, null: false

      # Which startup this was about. Optional, and it ties the reputation
      # system back into the project archive that already exists.
      t.references :project, type: :uuid, foreign_key: true

      t.integer :overall, null: false
      t.integer :responsiveness
      t.integer :process_clarity
      t.integer :terms_fairness
      t.integer :helpfulness_after

      t.boolean :would_work_with_again

      t.text :body

      t.string :state, null: false, default: "published"

      # Set when a moderator hides an entry, so the reason survives next to the
      # thing it applies to as well as in the audit log.
      t.text :moderation_note

      t.boolean :demo_record, null: false, default: false
      t.timestamps

      # One rating per member per investor, editable afterwards. Without this
      # the aggregate is trivially stuffable by one motivated person.
      t.index [ :investor_id, :author_id ], unique: true
      t.index :state
    end

    add_foreign_key :investor_ratings, :investors,
      column: [ :investor_id, :investor_rateable ],
      primary_key: [ :id, :rateable ],
      name: "investor_ratings_subject_is_not_a_natural_person"

    add_check_constraint :investor_ratings,
      "investor_rateable", name: "investor_ratings_require_a_rateable_subject"

    add_check_constraint :investor_ratings,
      "interaction_kind IN (#{quoted_list(INTERACTION_KINDS)})",
      name: "investor_ratings_interaction_kind_valid"

    add_check_constraint :investor_ratings,
      "state IN ('published','withdrawn','hidden_by_moderator')",
      name: "investor_ratings_state_valid"

    # `overall` is NOT NULL, so its bound needs no null branch; the optional
    # axes do. Written as one constraint per axis so a violation names the axis.
    AXES.each do |axis|
      add_check_constraint :investor_ratings,
        "#{axis} IS NULL OR (#{axis} BETWEEN 1 AND 5)",
        name: "investor_ratings_#{axis}_in_range"
    end

    add_check_constraint :investor_ratings,
      "body IS NULL OR length(body) <= 2000", name: "investor_ratings_body_length"

    # Curated collections — "Berlin pre-seed, writes first cheques". The
    # database answers "which investors exist"; a list answers "where would I
    # start", which is the question a founder actually has.
    create_table :investor_lists, id: :uuid do |t|
      t.string :title, null: false
      t.string :slug, null: false
      t.text :description
      t.references :curated_by, type: :uuid, foreign_key: { to_table: :people }
      t.string :state, null: false, default: "published"
      t.boolean :demo_record, null: false, default: false
      t.timestamps

      t.index :slug, unique: true
    end

    add_check_constraint :investor_lists,
      "state IN ('published','draft')", name: "investor_lists_state_valid"

    create_table :investor_list_entries, id: :uuid do |t|
      t.references :investor_list, type: :uuid, null: false, foreign_key: true
      t.references :investor, type: :uuid, null: false, foreign_key: true
      t.integer :position, null: false, default: 0

      # Why this one is on this list. The editorial value of a curated list is
      # almost entirely in this field.
      t.string :note, limit: 200
      t.timestamps

      t.index [ :investor_list_id, :investor_id ], unique: true,
        name: "index_investor_list_entries_uniqueness"
      t.index [ :investor_list_id, :position ]
    end

    reversible do |direction|
      direction.up do
        execute <<~SQL
          CREATE OR REPLACE FUNCTION investors_set_rateable() RETURNS trigger AS $$
          BEGIN
            NEW.rateable := NEW.kind IN (#{quoted_list(RATEABLE_KINDS)});
            RETURN NEW;
          END;
          $$ LANGUAGE plpgsql;

          CREATE TRIGGER investors_rateable_follows_kind
            BEFORE INSERT OR UPDATE ON investors
            FOR EACH ROW EXECUTE FUNCTION investors_set_rateable();
        SQL
      end

      direction.down do
        execute <<~SQL
          DROP TRIGGER IF EXISTS investors_rateable_follows_kind ON investors;
          DROP FUNCTION IF EXISTS investors_set_rateable();
        SQL
      end
    end
  end

  private

  def quoted_list(values)
    values.map { |value| "'#{value}'" }.join(",")
  end
end
