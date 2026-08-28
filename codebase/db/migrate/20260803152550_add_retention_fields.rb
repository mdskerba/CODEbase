# P0-7 and P0-8, the retention layer.
#
# §2.3 is blunt about why this exists: "As specified, nothing brings a user back
# after week one... Without something in this category, I would predict this
# project is dead by month five. This is the part of the plan I would push
# hardest on."
#
# The freshness timestamps already live on people (added with the profile).
# This adds the digest side.
class AddRetentionFields < ActiveRecord::Migration[8.1]
  def change
    change_table :people, bulk: true do |t|
      # "default" means "derive from status" — weekly for students, monthly for
      # alumni (P0-8). "never" is a first-class choice, not a hidden one (AC 2).
      t.string :digest_frequency, null: false, default: "default"

      t.datetime :last_digest_sent_at
      t.string :digest_unsubscribe_token
    end

    add_check_constraint :people,
      "digest_frequency IN ('default','weekly','monthly','never')",
      name: "people_digest_frequency_valid"

    add_index :people, :digest_unsubscribe_token, unique: true
    add_index :people, :last_digest_sent_at
  end
end
