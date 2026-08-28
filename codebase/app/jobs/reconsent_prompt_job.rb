# P0-9 retention: "Accounts with no login for 36 months receive a re-consent
# prompt; no response within 90 days triggers deletion."
#
# The deletion half is the part that needs care. It is automatic and
# irreversible, so it only ever fires for someone who was prompted, at a known
# address, and did not sign in for three further months — and every execution
# writes to the immutable audit log.
class ReconsentPromptJob < ApplicationJob
  queue_as :default

  DORMANT_AFTER = 36.months
  GRACE_PERIOD = 90.days

  def perform
    prompted = prompt_dormant_accounts
    deleted = delete_unanswered_accounts

    Rails.logger.info("[reconsent] prompted=#{prompted} deleted=#{deleted}")
  end

  private

  def prompt_dormant_accounts
    count = 0

    dormant.where(reconsent_prompted_at: nil).find_each do |person|
      next if person.contact_email.blank?

      PrivacyMailer.reconsent(person).deliver_later
      person.update_columns(reconsent_prompted_at: Time.current)
      count += 1
    end

    count
  end

  def delete_unanswered_accounts
    count = 0

    dormant.where(reconsent_prompted_at: ..GRACE_PERIOD.ago).find_each do |person|
      AdminAuditEvent.record!(
        action: AdminAuditEvent::ERASE_ACCOUNT,
        actor: nil,
        target: person,
        reason: "Automatic erasure: dormant for #{DORMANT_AFTER.inspect}, " \
                "re-consent prompt unanswered for #{GRACE_PERIOD.inspect}"
      )

      Privacy::Eraser.new(person).call
      count += 1
    end

    count
  end

  # last_seen_at falls back to created_at so an account that has never been
  # used still ages out rather than living forever.
  def dormant
    Person.where(
      "COALESCE(last_seen_at, created_at) <= ?", DORMANT_AFTER.ago
    )
  end
end
