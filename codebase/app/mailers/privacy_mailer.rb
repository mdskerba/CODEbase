class PrivacyMailer < ApplicationMailer
  def confirm_deletion(deletion_request)
    @person = deletion_request.person
    @url = confirm_account_deletion_url(token: deletion_request.confirmation_token)
    @expires_in = DeletionRequest::CONFIRMATION_WINDOW.inspect

    mail to: @person.contact_email, subject: "Confirm you want to delete your CODEbase account"
  end

  # Sent after erasure, to an address we no longer hold — which is exactly why
  # it is passed in rather than read from the record.
  def deletion_complete(name:, email:)
    @name = name

    mail to: email, subject: "Your CODEbase account has been deleted"
  end

  def reconsent(person)
    @person = person
    @url = settings_privacy_url
    @deadline = 90.days.from_now.to_date

    mail to: person.contact_email, subject: "Do you still want your CODEbase profile?"
  end
end
