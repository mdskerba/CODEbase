class AuthMailer < ApplicationMailer
  def magic_link(identity, token:, ip: nil)
    @identity = identity
    @person = identity.person
    @url = magic_link_url(token: token)
    @ip = ip
    @expires_in = Auth::MagicLink::TOKEN_TTL.inspect

    mail to: identity.email, subject: "Your CODEbase sign-in link"
  end

  def verify_linked_email(identity, token:)
    @identity = identity
    @person = identity.person
    @url = magic_link_url(token: token)

    mail to: identity.email, subject: "Confirm this address for CODEbase"
  end
end
