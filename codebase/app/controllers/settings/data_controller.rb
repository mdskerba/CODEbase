module Settings
  # Art. 15 export and Art. 17 erasure, both self-service (P0-9 AC 3, AC 4).
  #
  # "without administrator involvement" is the operative phrase in the PRD. A
  # right you have to email someone to exercise is a right with a gatekeeper.
  class DataController < ApplicationController
    # AC 3: complete within 30 seconds. It is generated synchronously because
    # one person's export is a handful of queries — a background job with a
    # download-link email would be slower and more machinery for no gain.
    def export
      exporter = Privacy::Exporter.new(current_person)

      current_person.data_exports.create!(
        state: "completed", requested_at: Time.current, completed_at: Time.current
      )

      send_data exporter.to_json_file,
        filename: "codebase-export-#{Date.current.iso8601}.json",
        type: "application/json",
        disposition: "attachment"
    end

    # A readable version of the same data, because most people asking what a
    # system holds about them cannot read JSON.
    def export_readable
      @export = Privacy::Exporter.new(current_person).as_json
      @person = current_person

      render layout: false, formats: [ :html ]
    end

    def confirm_deletion
      request_record = current_person.deletion_requests.pending.first ||
        current_person.deletion_requests.create!

      PrivacyMailer.confirm_deletion(request_record).deliver_later

      redirect_to settings_privacy_path,
        notice: "Check your email — we have sent a link to confirm. Nothing has been deleted yet."
    end

    # The irreversible step, reached only from the emailed link.
    def destroy
      request_record = DeletionRequest.find_by(confirmation_token: params[:token])

      if request_record.nil? || !request_record.confirmable?
        return redirect_to settings_privacy_path,
          alert: "That confirmation link has expired. Please start again."
      end

      person = request_record.person
      return head :forbidden unless person == current_person

      name = person.full_name
      email = person.contact_email

      request_record.update!(confirmed_at: Time.current)
      AdminAuditEvent.record!(action: AdminAuditEvent::ERASE_ACCOUNT, actor: person,
        reason: "Self-service erasure under Art. 17")

      Privacy::Eraser.new(person).call

      # AC 4: "confirmed by email". Sent after the fact, to an address we no
      # longer hold — which is the point.
      PrivacyMailer.deletion_complete(name: name, email: email).deliver_later if email.present?

      reset_session
      cookies.delete(ApplicationController::SESSION_COOKIE)

      redirect_to sign_in_path,
        notice: "Your account and personal data have been deleted. A confirmation is on its way."
    end
  end
end
