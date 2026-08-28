module Admin
  # A read-only view of the immutable log (P0-10 AC 4). Read-only in the UI
  # because it is read-only in the database — the trigger rejects UPDATE and
  # DELETE outright, so there is no "edit" to expose even if someone wanted one.
  class AuditController < ApplicationController
    before_action :require_admin_person

    def index
      render inertia: "Admin/Audit", props: {
        events: AdminAuditEvent.newest_first.limit(200).map do |event|
          {
            id: event.id,
            action: event.action,
            actor: event.actor_name,
            target: event.target_label,
            targetType: event.target_type,
            reason: event.reason,
            at: event.created_at.iso8601
          }
        end
      }
    end

    private

    def require_admin_person
      return if current_person&.admin?

      render inertia: "Errors/NotFound", props: {}, status: :not_found
    end
  end
end
