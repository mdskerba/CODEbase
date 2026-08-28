module Onboarding
  # The consent gate. Nothing about a new member reaches the database until this
  # form is submitted (P0-9 AC 1, P0-5 AC 4).
  #
  # This step is not skippable, and that is not an inconsistency with P0-5's
  # "each step is skippable": the skippable steps are the profile ones that
  # follow. Consent is the lawful basis for holding any of it.
  class ConsentsController < ApplicationController
    allow_unauthenticated

    before_action :load_pending_identity

    def show
      render inertia: "Onboarding/Consent", props: {
        email: @pending.email,
        fullName: @pending.full_name,
        policyVersion: PrivacyPolicy::CURRENT_VERSION,
        purposes: purpose_descriptions
      }
    end

    def create
      result = Auth::RegisterPerson.call(
        pending: @pending,
        consents: consent_params,
        ip: request.remote_ip,
        user_agent: request.user_agent
      )

      if result.success?
        # Apply anything the enrolment source knows before the member sees the
        # form, so step 2 is a confirmation rather than a questionnaire.
        # With NullSource wired in (OQ-3 unresolved) this is a no-op.
        Enrolment.apply_to(result.person, email: @pending.email)
        result.person.save

        Auth::PendingIdentity.clear(session)
        sign_in!(result.person)
        redirect_to onboarding_path, notice: "Welcome to CODEbase."
      else
        redirect_to onboarding_consent_path, alert: consent_error_message(result.error)
      end
    end

    private

    def load_pending_identity
      @pending = Auth::PendingIdentity.load(session)

      return if @pending.present? && !@pending.stale?

      Auth::PendingIdentity.clear(session)
      redirect_to sign_in_path, alert: "Please sign in again to continue."
    end

    def consent_params
      Consent::ONBOARDING_PURPOSES.index_with { |purpose| params.dig(:consents, purpose) }
    end

    def consent_error_message(error)
      case error
      when :consent_required
        "A profile cannot be created without consent to be listed in the directory."
      when :stale_credential, :missing_credential
        "That sign-in has expired. Please start again."
      when :already_registered
        "That account already exists. Please sign in."
      else
        error.to_s.presence || "Something went wrong. Please try again."
      end
    end

    # Plain English, one purpose at a time. A single "I agree to everything"
    # checkbox is precisely what Art. 6(1)(a) granularity rules out.
    def purpose_descriptions
      [
        {
          key: "directory_profile",
          required: true,
          title: "List me in the directory",
          body: "Store my profile and show it to other signed-in CODEbase members. " \
                "Without this there is no profile to keep, so this one is required."
        },
        {
          key: "contact_relay",
          required: false,
          title: "Let members send me an introduction",
          body: "Other members can send me a short message through CODEbase. " \
                "My email address is never shown to them — I choose whether to reply."
        },
        {
          key: "digest_email",
          required: false,
          title: "Send me the digest",
          body: "An occasional email about new members in my programme and new projects " \
                "matching my tags. I can change the frequency or turn it off at any time."
        }
      ]
    end
  end
end
