# AC 5: "Every relayed email carries a one-click 'stop receiving these' link
# honoured immediately."
#
# No login. The person clicking may be an alumnus whose Workspace account is
# gone and who has not yet linked a personal credential — precisely the person
# most likely to want out, and the one a login wall would trap.
class RelayUnsubscribesController < ApplicationController
  allow_unauthenticated

  # GET is a confirmation page rather than the action itself: mail clients and
  # security scanners prefetch links, and an unsubscribe that fires on prefetch
  # would silently opt people out of something they never clicked.
  def show
    person = find_by_token
    return render_gone if person.nil?

    render inertia: "Relay/Unsubscribe", props: {
      token: params[:token],
      alreadyUnsubscribed: person.relay_unsubscribed_at.present?
    }
  end

  # POST, including RFC 8058 List-Unsubscribe-Post one-click from the mail client.
  def create
    person = find_by_token
    return render_gone if person.nil?

    person.update!(relay_unsubscribed_at: Time.current, inbound_contact_enabled: false)

    # Consent withdrawal is a fact worth recording, not just a flag flip.
    Consent.record!(person: person, purpose: "contact_relay", granted: false,
      ip: request.remote_ip, user_agent: request.user_agent)

    render inertia: "Relay/Unsubscribe", props: { token: nil, alreadyUnsubscribed: true }
  end

  private

  def find_by_token
    token = params[:token].to_s
    return nil if token.blank?

    Person.find_by(relay_unsubscribe_token: token)
  end

  def render_gone
    render inertia: "Relay/Unsubscribe", props: { token: nil, invalid: true }, status: :gone
  end
end
