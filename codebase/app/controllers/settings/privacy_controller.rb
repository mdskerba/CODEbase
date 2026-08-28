module Settings
  # Everything P0-9 promises a member they can do for themselves: see what is
  # held, change what they agreed to, take a copy, and leave.
  class PrivacyController < ApplicationController
    def show
      render inertia: "Settings/Privacy", props: {
        consents: consent_state,
        policyVersion: PrivacyPolicy::CURRENT_VERSION,
        digestFrequency: current_person.digest_frequency,
        inboundContactEnabled: current_person.inbound_contact_enabled,
        contactEmail: current_person.contact_email,
        directoryListed: current_person.directory_listed,
        blockedPeople: blocked_people,
        pendingDeletion: current_person.deletion_requests.pending.exists?
      }
    end

    def update
      Privacy::ConsentRecorder.call(
        person: current_person,
        purposes: params.fetch(:consents, {}).permit!.to_h,
        ip: request.remote_ip,
        user_agent: request.user_agent
      )

      if params[:digest_frequency].present?
        current_person.update(digest_frequency: params[:digest_frequency])
      end

      redirect_to settings_privacy_path, notice: "Your choices have been saved."
    end

    private

    def consent_state
      Consent::PURPOSES.map do |purpose|
        {
          key: purpose,
          granted: Consent.granted?(current_person, purpose),
          required: purpose == Consent::REQUIRED_PURPOSE
        }
      end
    end

    def blocked_people
      current_person.contact_blocks.includes(:blocked).map do |block|
        { id: block.blocked_id, name: block.blocked.full_name }
      end
    end
  end
end
