module Auth
  # Creates a member, in one transaction, at the moment consent is given — and
  # never before (P0-9 AC 1).
  #
  # This is the only place in the application that brings a Person into
  # existence. Keeping it to one path is what makes "no personal data is
  # persisted before granular consent is recorded" checkable rather than
  # aspirational.
  class RegisterPerson
    Result = Struct.new(:person, :error, keyword_init: true) do
      def success? = person.present?
    end

    def self.call(...) = new(...).call

    def initialize(pending:, consents:, ip: nil, user_agent: nil)
      @pending = pending
      # An unchecked checkbox is simply absent from the params, so a missing or
      # nil value means "no". Note Boolean#cast returns nil (not false) for nil,
      # and Consent validates granted as strictly true or false — so without the
      # `== true` this raises and rolls back the entire registration.
      @consents = consents.to_h do |purpose, granted|
        [ purpose.to_s, ActiveModel::Type::Boolean.new.cast(granted) == true ]
      end
      @ip = ip
      @user_agent = user_agent
    end

    def call
      return Result.new(error: :missing_credential) if pending.blank?
      return Result.new(error: :stale_credential) if pending.stale?
      return Result.new(error: :already_registered) if identity_exists?

      # Without the required purpose there is no lawful basis to hold a profile
      # at all, so we create nothing.
      return Result.new(error: :consent_required) unless consents[Consent::REQUIRED_PURPOSE]

      Result.new(person: create_everything)
    rescue ActiveRecord::RecordInvalid => e
      Result.new(error: e.record.errors.full_messages.to_sentence.presence || :invalid)
    end

    private

    attr_reader :pending, :consents, :ip, :user_agent

    def identity_exists?
      Identity.exists?(provider: pending.provider, uid: pending.uid)
    end

    def create_everything
      Person.transaction do
        person = Person.create!(full_name: pending.full_name.presence || "New member")
        person.identities.create!(pending.to_identity_attributes)
        person.grant_role!("member")

        # Record every purpose that was offered, including the declines. A
        # missing row and a "no" are different facts, and only one of them is
        # evidence we asked.
        #
        # ONBOARDING_PURPOSES rather than PURPOSES, for that same reason: a
        # purpose this form never displayed has not been declined, it has not
        # been put. See the note on the constant.
        Consent::ONBOARDING_PURPOSES.each do |purpose|
          Consent.record!(
            person: person,
            purpose: purpose,
            granted: consents.fetch(purpose, false),
            ip: ip,
            user_agent: user_agent
          )
        end

        Event.record(Event::PROFILE_CREATED, person: person, provider: pending.provider)

        person
      end
    end
  end
end
