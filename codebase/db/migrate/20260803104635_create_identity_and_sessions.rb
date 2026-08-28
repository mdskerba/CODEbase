# P0-1's load-bearing constraint: "the account identity must not be the Google
# account." A first-party person_id is the primary key and Google is one linked
# identity provider among several, so the account survives Workspace
# deactivation whatever OQ-1's answer turns out to be.
#
# `people` is deliberately thin here — M3 adds the profile. This migration is
# only about proving who someone is and keeping them signed in.
class CreateIdentityAndSessions < ActiveRecord::Migration[8.1]
  def change
    create_table :people, id: :uuid do |t|
      t.string :full_name, null: false
      t.string :status, null: false, default: "student"

      # P0-10: suspend from search without deleting data.
      t.datetime :suspended_at
      t.string :suspension_reason

      t.timestamps
    end

    add_check_constraint :people, "status IN ('student','alumnus','paused')", name: "people_status_valid"

    create_table :identities, id: :uuid do |t|
      t.references :person, type: :uuid, null: false, foreign_key: true
      t.string :provider, null: false           # "google_oauth2" | "email_link"
      t.string :uid, null: false
      t.string :email, null: false              # encrypted, deterministic
      t.datetime :email_verified_at

      # The verified `hd` claim, recorded so we can tell a Workspace credential
      # from a personal one after the fact. Never derived from the email.
      t.string :hosted_domain

      # Bumped on each magic-link redemption to make those links single use.
      t.integer :login_token_version, null: false, default: 0

      t.datetime :last_used_at
      t.timestamps

      t.index [ :provider, :uid ], unique: true
      t.index :email
    end

    add_check_constraint :identities,
      "provider IN ('google_oauth2','email_link')", name: "identities_provider_valid"

    create_table :sessions, id: :uuid do |t|
      t.references :person, type: :uuid, null: false, foreign_key: true

      # Only the digest is stored. A database leak must not yield usable
      # session cookies.
      t.string :token_digest, null: false
      t.string :ip
      t.string :user_agent
      t.datetime :last_active_at, null: false
      t.datetime :expires_at, null: false
      t.datetime :revoked_at
      t.timestamps

      t.index :token_digest, unique: true
      t.index :expires_at
    end

    # Roles are a join table from day one, never an enum on people (P2-2).
    # Staff, faculty, mentors and partner companies are out of scope for v1 but
    # must not require a migration to add.
    create_table :person_roles, id: :uuid do |t|
      t.references :person, type: :uuid, null: false, foreign_key: true
      t.string :role, null: false
      t.datetime :granted_at, null: false
      t.references :granted_by, type: :uuid, foreign_key: { to_table: :people }
      t.datetime :revoked_at
      t.timestamps

      t.index [ :person_id, :role ], unique: true, where: "revoked_at IS NULL",
        name: "index_person_roles_active_uniqueness"
    end

    add_check_constraint :person_roles,
      "role IN ('member','admin','moderator','staff','faculty','mentor','partner')",
      name: "person_roles_role_valid"
  end
end
