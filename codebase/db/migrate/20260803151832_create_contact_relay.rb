# P0-6, the contact relay.
#
# The PRD is emphatic that this is "intentionally worse than a chat feature.
# The whole point is that the conversation leaves the platform, so we do not own
# an inbox, a moderation queue, a notification system, or a read-receipt design
# in v1. Resist all pressure to improve it before the directory has proven
# itself."
#
# So: no threads, no replies, no delivery state visible to the sender. One
# outbound message, relayed to an address the sender never sees, and the
# recipient replies by ordinary email if they choose — disclosing their address
# on their own terms.
class CreateContactRelay < ActiveRecord::Migration[8.1]
  def change
    create_table :contact_requests, id: :uuid do |t|
      t.references :sender, type: :uuid, null: false, foreign_key: { to_table: :people }
      t.references :recipient, type: :uuid, null: false, foreign_key: { to_table: :people }

      t.text :body, null: false

      # Rate limiting counts rows in this table rather than a cache. A cache
      # entry evicted under memory pressure would quietly reset someone's daily
      # allowance, and this is an abuse control.
      t.datetime :sent_at, null: false

      t.timestamps

      t.index [ :sender_id, :sent_at ]
      t.index [ :recipient_id, :sent_at ]
    end

    create_table :contact_blocks, id: :uuid do |t|
      t.references :blocker, type: :uuid, null: false, foreign_key: { to_table: :people }
      t.references :blocked, type: :uuid, null: false, foreign_key: { to_table: :people }
      t.datetime :created_at, null: false

      t.index [ :blocker_id, :blocked_id ], unique: true
    end

    change_table :people, bulk: true do |t|
      # AC 4: the recipient can disable inbound requests entirely.
      t.boolean :inbound_contact_enabled, null: false, default: true

      # AC 5: one-click "stop receiving these", honoured immediately and without
      # a login — the person clicking may be someone who can no longer sign in,
      # which is exactly when they most want it to work.
      t.string :relay_unsubscribe_token
      t.datetime :relay_unsubscribed_at
    end

    add_index :people, :relay_unsubscribe_token, unique: true
  end
end
