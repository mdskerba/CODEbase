module Dev
  # Sign in as any seeded member without Google credentials or a mail round
  # trip. This is what makes the directory demoable before anyone has been
  # through the Google Cloud console.
  #
  # The route is only drawn in development (see config/routes.rb) AND the
  # controller refuses to act outside it. Two independent guards, because one of
  # them being wrong is the kind of mistake that does not announce itself. A
  # request spec asserts the route does not exist in production.
  class SessionsController < ApplicationController
    allow_unauthenticated

    before_action :refuse_outside_development

    def new
      # The named test accounts are pinned to the top with their addresses
      # shown. Otherwise they are three rows in an alphabetical list of 120
      # synthetic people, which is the same as not being there.
      #
      # Emails are encrypted, so matching a suffix means decrypting in Ruby
      # rather than a LIKE. Acceptable only because this is development, where
      # the table holds a handful of rows.
      test_identities = Identity.includes(:person)
        .where(provider: "email_link")
        .select { |identity| identity.email.to_s.end_with?("@codebase.test") }
        .sort_by { |identity| identity.email }

      test_people = test_identities.map { |identity| serialize(identity.person, email: identity.email) }
      test_ids = test_identities.map(&:person_id)

      render inertia: "Dev/SignIn", props: {
        testAccounts: test_people,
        people: Person.active.where.not(id: test_ids).order(:full_name).limit(200).map { |person| serialize(person) }
      }
    end

    def create
      person = Person.active.find(params[:person_id])
      sign_in!(person)
      redirect_to root_path, notice: "Signed in as #{person.full_name} (development only)."
    end

    private

    def serialize(person, email: nil)
      {
        id: person.id, fullName: person.full_name, status: person.status,
        roles: person.roles, email: email
      }
    end

    def refuse_outside_development
      return if Rails.env.development?

      raise ActionController::RoutingError, "not found"
    end
  end
end
