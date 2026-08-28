class MagicLinksController < ApplicationController
  allow_unauthenticated only: %i[create show]

  # Requesting a link is unauthenticated and cheap to trigger, so it is a
  # natural target for both spamming an address and probing for membership.
  rate_limit to: 5, within: 15.minutes, only: :create,
    with: -> { redirect_to sign_in_path, alert: "Too many sign-in requests. Please wait a few minutes." }

  def create
    Auth::MagicLink.request(email: params[:email], ip: request.remote_ip)

    # Always the same response, whether or not that address has an account.
    # See the note in Auth::MagicLink — this response is the oracle we are
    # refusing to be.
    redirect_to sign_in_path,
      notice: "If that address belongs to a CODEbase account, a sign-in link is on its way."
  end

  def show
    person = Auth::MagicLink.redeem(params[:token])

    if person
      sign_in!(person)
      redirect_to root_path, notice: "You are signed in."
    else
      redirect_to sign_in_path,
        alert: "That link has expired or has already been used. Request a new one."
    end
  end
end
