# Named accounts you can actually sign in as, for development and manual QA.
#
# The demo seed (db/seeds/demo.rb) creates 120 people with no Identity records,
# so none of them can log in — they exist to fill the directory, not to be
# inhabited. These three can: each has a verified `email_link` identity, so both
# the magic-link flow and /dev/sign-in work against them.
#
# Addresses use the reserved .test TLD (RFC 2606), which can never resolve to a
# real mailbox. Do not put real @code.berlin addresses here: a seed file that
# invents plausible-real addresses is one copy-paste away from being pointed at
# a real person's account.
#
# Flagged `demo_record: true`, so `bin/rails db:demo:purge` removes them along
# with everything else synthetic.
module Seeds
  module TestAccounts
    ACCOUNTS = [
      {
        email: "member@codebase.test",
        full_name: "Testy Member",
        status: "student",
        programme: "se",
        headline: "Test account — a current student, plain member role",
        roles: %w[member]
      },
      {
        email: "alumnus@codebase.test",
        full_name: "Testy Alumnus",
        status: "alumnus",
        programme: "ddi",
        headline: "Test account — graduated, for alumni-only visibility paths",
        roles: %w[member]
      },
      {
        email: "admin@codebase.test",
        full_name: "Testy Admin",
        status: "alumnus",
        programme: "se",
        headline: "Test account — reaches /admin/reports and the audit log",
        roles: %w[member admin moderator]
      }
    ].freeze

    # Refuses outside development and test for the same reason the dev sign-in
    # controller does: one guard is a typo away from being no guard.
    def self.call(io: $stdout)
      raise "Refusing to create test accounts outside development and test" unless permitted_environment?

      semesters = Semester.chronological.to_a
      if semesters.empty?
        io.puts "  vocabulary missing — run bin/rails db:seed first"
        return []
      end

      ACCOUNTS.map { |attributes| upsert(attributes, semesters, io) }
    end

    def self.permitted_environment?
      Rails.env.development? || Rails.env.test?
    end

    # Idempotent: re-running adopts the existing person rather than creating a
    # second one, so the accounts survive a re-seed with their profile edits.
    def self.upsert(attributes, semesters, io)
      identity = Identity.find_by(provider: "email_link", uid: attributes[:email])
      person = identity&.person || Person.find_by(full_name: attributes[:full_name])

      graduated = attributes[:status] == "alumnus"
      cohort = semesters[semesters.size / 3] || semesters.first

      person ||= Person.create!(full_name: attributes[:full_name], demo_record: true)
      person.update!(
        status: attributes[:status],
        programme: attributes[:programme],
        cohort: cohort,
        graduation_semester: graduated ? (semesters[semesters.index(cohort) + 3] || semesters.last) : nil,
        headline: attributes[:headline],
        contact_email: attributes[:email],
        freshness_confirmed_at: Time.current,
        suspended_at: nil,
        demo_record: true
      )

      attributes[:roles].each { |role| person.grant_role!(role) }

      # Every purpose granted, so the account is listed, contactable and
      # digestable — a test account that is invisible in the directory tests
      # very little.
      Consent::PURPOSES.each do |purpose|
        next if Consent.granted?(person, purpose)

        Consent.record!(person: person, purpose: purpose, granted: true)
      end

      identity ||= person.identities.new(provider: "email_link", uid: attributes[:email])
      identity.email = attributes[:email]
      identity.email_verified_at ||= Time.current
      identity.save!

      io.puts "  #{attributes[:email].ljust(24)} #{person.full_name} (#{person.status}, #{person.roles.join(', ')})"

      person
    end

    # Attach a real address — your own — to an account on this machine, so you
    # can sign in as yourself rather than as Testy Admin.
    #
    # Deliberately NOT part of ACCOUNTS and deliberately taking the address as
    # an argument: a real personal address must not be committed to the repo.
    # It lives in your local database and nowhere else. Run it as:
    #
    #   bin/rails "db:demo:link[you@code.berlin,Your Name]"
    #
    # Not flagged demo_record, so `db:demo:purge` will not quietly delete the
    # account you sign in with.
    def self.link!(email:, full_name: nil, admin: true, io: $stdout)
      raise "Refusing to link an account outside development and test" unless permitted_environment?

      normalized = email.to_s.strip.downcase
      raise "#{email.inspect} does not look like an email address" unless normalized.match?(URI::MailTo::EMAIL_REGEXP)

      identity = Identity.find_by(provider: "email_link", uid: normalized)
      person = identity&.person || Person.find_or_create_by!(full_name: full_name.presence || normalized)

      person.update!(status: person.status || "student", suspended_at: nil)
      person.grant_role!("member")
      %w[admin moderator].each { |role| person.grant_role!(role) } if admin

      Consent::PURPOSES.each do |purpose|
        next if Consent.granted?(person, purpose)

        Consent.record!(person: person, purpose: purpose, granted: true)
      end

      identity ||= person.identities.new(provider: "email_link", uid: normalized)
      identity.email = normalized
      identity.email_verified_at ||= Time.current
      identity.save!

      io.puts "  #{normalized} -> #{person.full_name} (#{person.roles.join(', ')})"

      person
    end

    # A link you can paste straight into the browser, so a manual test needs no
    # mail round trip. Single use and 15 minutes, same as a real one.
    def self.magic_link_url(person)
      identity = person.identities.find_by(provider: "email_link")
      return nil if identity.nil?

      Rails.application.routes.url_helpers.magic_link_url(
        token: Auth::MagicLink.generate_token(identity),
        **Rails.application.config.action_mailer.default_url_options
      )
    end
  end
end
