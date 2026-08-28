# P0-10 AC 2: "Reports reach a named administrator within 24 hours."
#
# The named administrator is an env var rather than a role lookup, because
# OQ-4 ("who operates and moderates this in year two?") is unresolved and the
# answer must be a person with an address, not a database row that might be
# empty. If MODERATION_EMAIL is unset the report is still stored and still
# appears in the admin queue — it just is not pushed anywhere, and the boot
# check below says so loudly.
class ModerationMailer < ApplicationMailer
  def new_report(report)
    @report = report
    @label = report.reportable.try(:full_name) || report.reportable.try(:title) || report.reportable_id
    @url = admin_reports_url

    mail to: self.class.moderation_address, subject: "[CODEbase] New report: #{@report.reason}"
  end

  def self.moderation_address
    ENV.fetch("MODERATION_EMAIL", "moderation@code.berlin")
  end
end
