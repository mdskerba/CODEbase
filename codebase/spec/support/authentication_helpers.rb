# Signs a request spec in by going through a real sign-in route, rather than by
# stubbing current_person or hand-forging a cookie.
#
# The stubbing approach would let a broken session layer pass every request spec
# in the suite, which rather defeats the point of having them. This costs one
# extra request per spec and exercises Auth::MagicLink, Auth::SessionManager and
# the signed cookie for real.
module AuthenticationHelpers
  def sign_in_as(person)
    identity = person.identities.find_by(provider: "email_link") ||
      create(:identity, :email_link, person: person)

    get magic_link_path(token: Auth::MagicLink.generate_token(identity))

    person
  end
end

RSpec.configure do |config|
  config.include AuthenticationHelpers, type: :request
end
