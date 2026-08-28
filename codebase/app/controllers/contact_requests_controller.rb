class ContactRequestsController < ApplicationController
  def create
    recipient = Person.listed.find_by(id: params[:person_id])
    return render_not_found if recipient.nil?

    request_record = ContactRequest.new(
      sender: current_person,
      recipient: recipient,
      body: params[:body]
    )

    if request_record.save
      ContactRelayMailer.introduction(request_record).deliver_later
      Event.record(Event::CONTACT_REQUEST_SENT,
        person: current_person, session_key: session[:search_session_key])

      # AC 6: the sender sees "sent" and nothing more. No delivery state, no
      # open or read status, no indication of whether it was even accepted for
      # delivery — none of which is the sender's business, and all of which
      # would be the first step towards owning an inbox.
      redirect_to person_path(recipient), notice: "Sent."
    else
      redirect_to person_path(recipient), alert: request_record.errors.full_messages.to_sentence
    end
  end

  # AC 4: block a sender.
  def block
    blocked = Person.find_by(id: params[:person_id])
    return render_not_found if blocked.nil?

    ContactBlock.find_or_create_by!(blocker: current_person, blocked: blocked)
    redirect_to person_path(blocked), notice: "Blocked. They will not be able to contact you."
  rescue ActiveRecord::RecordInvalid => e
    redirect_to person_path(blocked), alert: e.record.errors.full_messages.to_sentence
  end

  private

  def render_not_found
    render inertia: "Errors/NotFound", props: {}, status: :not_found
  end
end
