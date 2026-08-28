# Consent::PURPOSES is enumerated in a check constraint as well as in Ruby, so
# adding a purpose is a migration and not only a constant.
#
# That the database caught this — the demo seed failed on the constraint the
# first time it tried to record the new purpose — is the constraint doing its
# job. A purpose that exists in Ruby but not in the database would have failed
# on the first real member instead.
class AddInvestorRatingsConsentPurpose < ActiveRecord::Migration[8.1]
  OLD = %w[directory_profile contact_relay digest_email].freeze
  NEW = (OLD + %w[investor_ratings]).freeze

  def up
    swap_constraint(NEW)
  end

  def down
    # Withdrawal is recorded as a new row rather than an update, so rolling back
    # has to remove the rows the constraint would now reject. They are consent
    # records for a purpose that no longer exists, which is the one case where
    # deleting them loses nothing.
    execute "DELETE FROM consents WHERE purpose = 'investor_ratings'"
    swap_constraint(OLD)
  end

  private

  def swap_constraint(purposes)
    remove_check_constraint :consents, name: "consents_purpose_valid"
    add_check_constraint :consents,
      "purpose IN (#{purposes.map { |p| "'#{p}'" }.join(',')})",
      name: "consents_purpose_valid"
  end
end
