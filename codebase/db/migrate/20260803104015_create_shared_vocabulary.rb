# The vocabulary every other table references: semesters (cohort, graduation,
# project range), tags (skills, tech, domain) and cities (the map in P1-4).
#
# UUID primary keys throughout, for two reasons:
#   1. Taggings are polymorphic and will point at people and projects. Mixing
#      bigint and uuid primary keys across a polymorphic association does not
#      work, so the choice has to be made once, here, for everything.
#   2. Sequential ids in URLs would let any signed-in member enumerate the whole
#      directory and read off exact membership counts. For a members-only
#      directory under GDPR that is a needless disclosure.
class CreateSharedVocabulary < ActiveRecord::Migration[8.1]
  def change
    create_table :semesters, id: :uuid do |t|
      t.string :season, null: false          # "winter" | "summer"
      t.integer :year, null: false
      t.date :starts_on
      t.date :ends_on
      t.timestamps

      t.index [ :season, :year ], unique: true
      t.index [ :year, :season ]
    end

    create_table :tags, id: :uuid do |t|
      t.string :kind, null: false            # "skill" | "tech" | "domain"
      t.string :slug, null: false
      t.string :label, null: false
      t.boolean :curated, null: false, default: false
      t.references :merged_into, type: :uuid, foreign_key: { to_table: :tags }, index: true
      t.timestamps

      t.index [ :kind, :slug ], unique: true
    end

    # Trigram index so the tag autocomplete and the zero-result advisor's
    # "nearest tag" suggestion (P0-4 AC 5) stay fast.
    add_index :tags, :slug, using: :gin, opclass: :gin_trgm_ops, name: "index_tags_on_slug_trgm"

    create_table :taggings, id: :uuid do |t|
      t.references :tag, type: :uuid, null: false, foreign_key: true
      t.references :taggable, type: :uuid, null: false, polymorphic: true
      t.timestamps

      t.index [ :tag_id, :taggable_type, :taggable_id ], unique: true, name: "index_taggings_uniqueness"
    end

    create_table :cities, id: :uuid do |t|
      t.string :name, null: false
      t.string :country_code, null: false, limit: 2
      t.string :country, null: false
      t.decimal :lat, precision: 9, scale: 6, null: false
      t.decimal :lng, precision: 9, scale: 6, null: false
      t.timestamps

      t.index [ :name, :country_code ], unique: true
    end

    add_index :cities, :name, using: :gin, opclass: :gin_trgm_ops, name: "index_cities_on_name_trgm"

    add_check_constraint :cities, "lat BETWEEN -90 AND 90", name: "cities_lat_range"
    add_check_constraint :cities, "lng BETWEEN -180 AND 180", name: "cities_lng_range"
    add_check_constraint :semesters, "season IN ('winter','summer')", name: "semesters_season_valid"
    add_check_constraint :tags, "kind IN ('skill','tech','domain')", name: "tags_kind_valid"
  end
end
