module Retention
  # P0-7. The mechanism that stops the directory decaying into "a graveyard of
  # stale entries" (§2.1).
  #
  # Deliberately gentle. The prompt is dismissible, capped at once per 30 days
  # regardless of how many times it is dismissed, and confirming takes one tap
  # with no form. A profile that goes unconfirmed is marked and demoted — never
  # hidden and never deleted, because a stale profile is still the only route to
  # that person.
  class Freshness
    PROMPT_AFTER = Person::FRESHNESS_PROMPT_AFTER   # 180 days
    PROMPT_COOLDOWN = 30.days
    STALE_AFTER = Person::STALE_AFTER               # 18 months

    Prompt = Struct.new(:kind, :headline, :body, :confirm_label, keyword_init: true)

    def initialize(person)
      @person = person
    end

    # The prompt to show on this login, or nil. At most one at a time: stacking
    # two nags on someone who just signed in is how people learn to dismiss
    # without reading.
    def prompt
      return graduation_prompt if graduation_prompt_due?
      return freshness_prompt if person.due_for_freshness_prompt?

      nil
    end

    # AC 2: "'Still accurate' resets the freshness timestamp without opening an
    # edit form." One tap is the whole point — anything heavier and people skip
    # it, and the metric it feeds (G4) measures taps rather than truth.
    def confirm!
      person.update!(freshness_confirmed_at: Time.current, freshness_prompted_at: Time.current)
    end

    # AC 1: at most once per 30 days per person, "regardless of dismissals".
    def dismiss!
      person.update!(freshness_prompted_at: Time.current)
    end

    def dismiss_graduation_prompt!
      person.update!(graduation_prompt_shown_at: Time.current)
    end

    private

    attr_reader :person

    def freshness_prompt
      Prompt.new(
        kind: "freshness",
        headline: still_headline,
        body: "Your profile has not been confirmed in #{months_since_confirmation} months. " \
              "Confirming takes one tap and keeps you findable.",
        confirm_label: "Still accurate"
      )
    end

    # Quotes their own headline back at them where there is one — a concrete
    # "still working on X?" is answerable in a second, where "please review your
    # profile" is a chore.
    def still_headline
      return "Still working on \"#{person.headline.truncate(60)}\"?" if person.headline.present?

      "Is your profile still accurate?"
    end

    def months_since_confirmation
      reference = person.freshness_confirmed_at || person.created_at
      return 0 if reference.blank?

      ((Time.current - reference) / 1.month).floor
    end

    # AC 4 / story 7: prompt in the final semester to add a personal credential
    # and review visibility. This is the single highest-leverage moment for G2 —
    # afterwards we are chasing people at an address that no longer works.
    def graduation_prompt_due?
      return false if person.graduation_prompt_shown_at.present?
      return false if person.durable_without_workspace?

      semester = person.graduation_semester
      return false if semester.nil?

      # "Final semester" means the one they graduate in, or the one just before.
      semester.current? || (semester.starts_on.present? && semester.starts_on <= 6.months.from_now)
    end

    def graduation_prompt
      Prompt.new(
        kind: "graduation",
        headline: "Add a personal email before you graduate",
        body: "Your account currently depends on your @code.berlin Google account. " \
              "Once that is deactivated you would lose access to CODEbase — and to everyone in it. " \
              "Adding a personal address takes a moment. It is also worth checking what your " \
              "profile shows now that you are leaving.",
        confirm_label: "Add an address"
      )
    end
  end
end
