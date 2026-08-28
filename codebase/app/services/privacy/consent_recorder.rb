module Privacy
  # The one place consent changes are written, so the side effects of a
  # withdrawal cannot be forgotten in one code path and remembered in another.
  #
  # P0-9 AC 2: "Consent can be withdrawn per-purpose, and withdrawing directory
  # consent removes the profile from search within 60 seconds."
  class ConsentRecorder
    def self.call(person:, purposes:, ip: nil, user_agent: nil)
      new(person: person, purposes: purposes, ip: ip, user_agent: user_agent).call
    end

    def initialize(person:, purposes:, ip: nil, user_agent: nil)
      @person = person
      @purposes = purposes.to_h { |key, value| [ key.to_s, ActiveModel::Type::Boolean.new.cast(value) == true ] }
      @ip = ip
      @user_agent = user_agent
    end

    def call
      Person.transaction do
        purposes.each do |purpose, granted|
          next unless Consent::PURPOSES.include?(purpose)
          next if Consent.granted?(person, purpose) == granted

          Consent.record!(person: person, purpose: purpose, granted: granted,
            ip: ip, user_agent: user_agent)
        end

        apply_side_effects
      end

      person
    end

    private

    attr_reader :person, :purposes, :ip, :user_agent

    def apply_side_effects
      attributes = {}

      # Immediate, not "within 60 seconds". The denormalised flag is what
      # Person.listed reads, so the profile leaves search on the same request.
      attributes[:directory_listed] = Consent.granted?(person, Consent::REQUIRED_PURPOSE)

      # Withdrawing the relay purpose has to actually stop the relay, not just
      # record an intention.
      unless Consent.granted?(person, "contact_relay")
        attributes[:inbound_contact_enabled] = false
      end

      unless Consent.granted?(person, "digest_email")
        attributes[:digest_frequency] = "never"
      end

      # Exactly the directory_listed rule, applied to ratings: one denormalised
      # flag, flipped in the same request, rather than a mutation of each
      # rating's own state.
      #
      # Keeping it out of the rating's state is what makes the switch symmetric.
      # Withdrawal hides every rating immediately; granting it again brings back
      # the ones the author still wants published, and leaves the ones they
      # withdrew by hand withdrawn. Writing consent into the state column could
      # not tell those two apart, and it left the withdrawal undoable without
      # re-consenting — by the member's own "Restore it" button, and by a
      # moderator unhiding an entry.
      #
      # Art. 7(3) is satisfied either way: the processing stops. Art. 17 erasure
      # is a different act, and it deletes the rows — see Privacy::Eraser.
      attributes[:investor_ratings_listed] = Consent.granted?(person, "investor_ratings")

      person.update!(attributes)
    end
  end
end
