module Admin
  # P0-10 AC 3: "An administrator can suspend a profile from search without
  # deleting data." Suspension is reversible and destroys nothing — the
  # moderation tool for a directory should not be a delete button.
  class ReportsController < ApplicationController
    before_action :require_moderator

    def index
      render inertia: "Admin/Reports", props: {
        reports: Report.includes(:reporter, :handled_by).newest_first.limit(100).map { |r| report_payload(r) },
        openCount: Report.open_reports.count
      }
    end

    def suspend
      person = Person.find(params[:person_id])
      person.update!(suspended_at: Time.current, suspension_reason: params[:reason])

      # A suspended member's live sessions have to stop working immediately,
      # or suspension is only a change to what other people see.
      Auth::SessionManager.revoke_all_for(person)

      AdminAuditEvent.record!(action: AdminAuditEvent::SUSPEND_PERSON, actor: current_person,
        target: person, reason: params[:reason])

      redirect_to admin_reports_path, notice: "#{person.full_name} suspended. No data has been deleted."
    end

    def unsuspend
      person = Person.find(params[:person_id])
      person.update!(suspended_at: nil, suspension_reason: nil)

      AdminAuditEvent.record!(action: AdminAuditEvent::UNSUSPEND_PERSON, actor: current_person,
        target: person, reason: params[:reason])

      redirect_to admin_reports_path, notice: "#{person.full_name} reinstated."
    end

    def resolve
      report = Report.find(params[:id])
      report.resolve!(state: params[:state], by: current_person, resolution: params[:resolution])

      redirect_to admin_reports_path, notice: "Report marked as #{params[:state]}."
    end

    private

    def require_moderator
      return if current_person&.moderator?

      render inertia: "Errors/NotFound", props: {}, status: :not_found
    end

    def report_payload(report)
      {
        id: report.id,
        reason: report.reason,
        reasonLabel: Report::REASON_LABELS.fetch(report.reason, report.reason),
        details: report.details,
        state: report.state,
        reportedAt: report.created_at.iso8601,
        reporter: report.reporter&.full_name,
        handledBy: report.handled_by&.full_name,
        target: {
          type: report.reportable_type,
          id: report.reportable_id,
          label: AdminAuditEvent.target_label_for(report.reportable) ||
            report.reportable.try(:full_name) || report.reportable.try(:title),
          suspended: report.reportable.try(:suspended?) || false
        }
      }
    end
  end
end
