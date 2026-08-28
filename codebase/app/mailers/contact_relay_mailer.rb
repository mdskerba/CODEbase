# The one place the recipient's address is used. It is read here, handed to the
# mail transport, and never returned to any caller — which is what makes P0-6
# AC 2 ("never rendered in the UI or exposed via any API response") hold.
class ContactRelayMailer < ApplicationMailer
  def introduction(contact_request)
    @request = contact_request
    @sender = contact_request.sender
    @recipient = contact_request.recipient
    @sender_profile_url = person_url(@sender)
    @unsubscribe_url = relay_unsubscribe_url(token: @recipient.relay_unsubscribe_token!)

    # The recipient replies to the sender directly, by ordinary email, if they
    # choose. That is the whole design: the conversation leaves the platform,
    # and the recipient discloses their own address on their own terms.
    mail(
      to: @recipient.contact_email,
      reply_to: @sender.contact_email.presence,
      subject: "#{@sender.full_name} would like an introduction (CODEbase)",
      # RFC 8058: makes the mail client's own unsubscribe button work, which is
      # a better experience than hunting for the link and reduces spam reports.
      "List-Unsubscribe": "<#{@unsubscribe_url}>",
      "List-Unsubscribe-Post": "List-Unsubscribe=One-Click"
    )
  end
end
