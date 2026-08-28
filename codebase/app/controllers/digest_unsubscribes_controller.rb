# P0-8 AC 4: "Unsubscribe works in one click without login."
#
# Same reasoning as the relay unsubscribe: the person who most wants out may be
# the one who can no longer sign in.
class DigestUnsubscribesController < ApplicationController
  allow_unauthenticated

  def show
    person = find_by_token
    return render_gone if person.nil?

    render inertia: "Digest/Unsubscribe", props: {
      token: params[:token],
      alreadyUnsubscribed: person.digest_frequency == "never"
    }
  end

  def create
    person = find_by_token
    return render_gone if person.nil?

    person.update!(digest_frequency: "never")
    Consent.record!(person: person, purpose: "digest_email", granted: false,
      ip: request.remote_ip, user_agent: request.user_agent)

    render inertia: "Digest/Unsubscribe", props: { token: nil, alreadyUnsubscribed: true }
  end

  private

  def find_by_token
    token = params[:token].to_s
    return nil if token.blank?

    Person.find_by(digest_unsubscribe_token: token)
  end

  def render_gone
    render inertia: "Digest/Unsubscribe", props: { token: nil, invalid: true }, status: :gone
  end
end
