# Synthetic demo content, so the directory can be looked at rather than
# imagined. Phase 0: "A directory that launches empty does not recover."
#
# Every record is flagged `demo_record: true` and can be removed with
# `bin/rails db:demo:purge`. Nothing here is a real person. Names are drawn
# from a fixed list of computing figures, mostly long dead, precisely so nobody
# mistakes a seed row for a member — and so no invented name accidentally
# collides with an actual student.
module Seeds
  module Demo
    PEOPLE_COUNT = 120
    PROJECT_COUNT = 90

    FIRST_NAMES = %w[
      Ada Grace Alan Katherine Margaret Barbara Edsger Donald Frances Jean
      Radia Shafi Barbara Adele Karen Sophie Hedy Annie Evelyn Mary Dorothy
      Lynn Carol Erna Kathleen Ruth Marlyn Betty Jean Klara Ida Milly Joan
      Elsie Thelma Irma Mildred Beatrice Margaret Anita Lois Sister Susan
    ].freeze

    LAST_NAMES = %w[
      Lovelace Hopper Turing Johnson Hamilton Liskov Dijkstra Knuth Allen Bartik
      Perlman Goldwasser Jordan Goldstine Sparck Wilkes Lamarr Easley Boyd Keller
      Vaughan Conway Shaw Hoover Schneider Antonelli Holberton Sammet Bachman
      Rhodes Wescoff Meltzer Spence Teitelbaum Snyder Ross Koss Nygaard Clarke
    ].freeze

    HEADLINES = [
      "Building a tool that finds prior theses by topic",
      "Trying to make German bureaucracy legible to newcomers",
      "Working on accessible data visualisation for screen readers",
      "Running a small studio doing client work in Neukölln",
      "Researching how students actually choose their electives",
      "Making a mobile app for tracking bike infrastructure gaps",
      "Building internal tooling at a mid-size fintech",
      "Freelancing on design systems, mostly for public sector clients",
      "Writing a thesis on compiler error message design",
      "Between things — happy to talk to anyone about anything",
      "Teaching an intro programming course and rethinking how it's taught",
      "Prototyping a hardware sensor for indoor air quality",
      "Working on a climate data pipeline nobody asked for",
      "Doing user research for a health startup in Kreuzberg",
      "Rebuilding our design system for the third time"
    ].freeze

    CAN_HELP_WITH = [
      "German freelancing and tax registration", "Negotiating a thesis with an industry partner",
      "Getting a React Native app through App Store review", "Postgres query performance",
      "Applying for a working student position", "Design critique, honestly given",
      "Finding a flat in Berlin without losing your mind", "Writing a research proposal",
      "Moving from design into engineering", "Cold-emailing people who don't know you",
      "Preparing for a technical interview", "Setting up CI that isn't miserable",
      "Accessibility audits", "Talking through whether to drop out",
      "Getting a visa sorted as a non-EU student", "Pricing freelance work"
    ].freeze

    PROJECT_TITLES = [
      "Thesis Finder", "Mensa Menu", "Campus Swap", "Study Group Matcher",
      "Bike Rack Map", "Elective Explorer", "Room Booker", "Print Queue",
      "Grade Calculator", "Alumni Atlas", "Reading List", "Lab Slot Booker",
      "Neukölln Noise Map", "Air Quality Sensor", "Bureaucracy Buddy",
      "Freelance Invoice Helper", "Design System Starter", "Accessibility Linter",
      "Commit Archaeology", "Semester Planner"
    ].freeze

    PROJECT_SUFFIXES = [ "", " v2", " (rewrite)", " Redux", " Lite", " Pro", " Next" ].freeze

    ONE_LINERS = [
      "Find prior work on a topic before you start from scratch.",
      "A small tool that solves one annoying thing properly.",
      "Built for a course, kept alive because people used it.",
      "An experiment that did not go anywhere, documented anyway.",
      "Shipped, used by about forty people, still maintained.",
      "A prototype that answered a question and then stopped."
    ].freeze

    def self.call(io: $stdout)
      raise "Refusing to seed demo data in production" if Rails.env.production?

      random = Random.new(20260803)  # Deterministic: the same seed every time.
      semesters = Semester.chronological.to_a
      cities = City.where(name: %w[Berlin Munich Hamburg Amsterdam London Zurich Vienna
                                   Lisbon Barcelona Copenhagen Stockholm Paris]).to_a
      skill_tags = Tag.curated.where(kind: %w[skill tech]).to_a
      domain_tags = Tag.curated.where(kind: "domain").to_a

      if semesters.empty? || cities.empty? || skill_tags.empty?
        io.puts "  vocabulary missing — run bin/rails db:seed first"
        return
      end

      people = create_people(random, semesters, cities, skill_tags, io)
      create_projects(random, people, semesters, skill_tags, domain_tags, io)
      create_investor_ratings(random, cities, domain_tags, io)

      io.puts "  demo data ready. Remove it with: bin/rails db:demo:purge"
    end

    def self.create_people(random, semesters, cities, skill_tags, io)
      created = []

      # Coprime strides through both lists, so 120 people get 120 distinct
      # pairings rather than the same first name with a numeric suffix.
      names = FIRST_NAMES.uniq.product(LAST_NAMES.uniq).shuffle(random: random)

      PEOPLE_COUNT.times do |index|
        first, last = names[index]
        name = "#{first} #{last}"

        next if Person.exists?(full_name: name)

        cohort = semesters[random.rand(semesters.size - 4)]
        # Roughly two-thirds alumni, which is what a directory looks like after
        # a few years — and makes the alumni-only visibility paths exercisable.
        graduated = random.rand < 0.65

        person = Person.create!(
          full_name: name,
          status: graduated ? "alumnus" : "student",
          programme: Person::PROGRAMMES[random.rand(Person::PROGRAMMES.size)],
          cohort: cohort,
          graduation_semester: graduated ? semesters[semesters.index(cohort) + 3] : nil,
          # Stride through the list rather than sampling, so a page of results
          # does not show the same sentence three times running.
          headline: random.rand < 0.85 ? HEADLINES[index % HEADLINES.size] : nil,
          bio: random.rand < 0.5 ? "Studied at CODE, still around. This is synthetic demo content." : nil,
          city: random.rand < 0.75 ? cities[random.rand(cities.size)] : nil,
          can_help_with: CAN_HELP_WITH.sample(random.rand(4), random: random),
          looking_for: Person::LOOKING_FOR_OPTIONS.sample(random.rand(3), random: random),
          contact_email: "demo-#{index}@example.invalid",
          freshness_confirmed_at: random.rand(400).days.ago,
          demo_record: true
        )

        person.grant_role!("member")

        # Consent is what makes them listed and contactable, so the demo data
        # exercises the same gates a real member goes through.
        Consent::PURPOSES.each do |purpose|
          Consent.record!(person: person, purpose: purpose,
            granted: purpose == Consent::REQUIRED_PURPOSE || random.rand < 0.7)
        end

        skill_tags.sample(1 + random.rand(4), random: random).each do |tag|
          person.taggings.find_or_create_by!(tag: tag)
        end

        created << person
      end

      io.puts "  demo people: #{created.size} created (#{Person.where(demo_record: true).count} total)"
      created
    end

    def self.create_projects(random, people, semesters, skill_tags, domain_tags, io)
      return io.puts("  demo projects: no people to attach them to") if people.empty?

      created = 0

      PROJECT_COUNT.times do |index|
        title = "#{PROJECT_TITLES[index % PROJECT_TITLES.size]}" \
                "#{PROJECT_SUFFIXES[(index / PROJECT_TITLES.size) % PROJECT_SUFFIXES.size]}"
        next if Project.exists?(title: title)

        start_index = random.rand(semesters.size - 2)
        owner = people[random.rand(people.size)]

        project = Project.create!(
          title: title,
          one_liner: ONE_LINERS[random.rand(ONE_LINERS.size)],
          description: "Synthetic demo project. Created so the archive is not empty.",
          type_of: Project::TYPES[random.rand(Project::TYPES.size)],
          status: Project::STATUSES[random.rand(Project::STATUSES.size)],
          start_semester: semesters[start_index],
          end_semester: random.rand < 0.7 ? semesters[start_index + 1] : nil,
          created_by: owner,
          looking_for: random.rand < 0.2 ? [ "A designer" ] : [],
          demo_record: true
        )

        project.memberships.create!(person: owner, state: "confirmed", role: "Creator")

        # A realistic mix of confirmed and still-pending credits, so the
        # attribution rules are visible in the demo rather than theoretical.
        people.sample(random.rand(3), random: random).each do |collaborator|
          next if collaborator == owner

          membership = project.memberships.create!(person: collaborator, state: "pending",
            invited_by: owner)
          membership.confirm! if random.rand < 0.75
        end

        (skill_tags.sample(2, random: random) + domain_tags.sample(1, random: random)).each do |tag|
          project.taggings.find_or_create_by!(tag: tag)
        end

        created += 1
      end

      io.puts "  demo projects: #{created} created (#{Project.where(demo_record: true).count} total)"
    end

    # Synthetic firms, and synthetic accounts of dealing with them.
    #
    # THE FIRMS HERE ARE INVENTED, and that is not a stylistic choice. A seeded
    # rating attached to a real fund's real name would be a fabricated statement
    # about an identifiable company sitting in the repository — libellous the
    # moment anyone screenshots it, and a lie about what members think either
    # way. So the curated seed (db/seeds/investors.rb) carries real firms and no
    # ratings, and this carries ratings and no real firms. The two never cross.
    #
    # The names follow the same convention as the demo people: recognisably
    # invented, so nobody mistakes one for a real investor.
    DEMO_INVESTORS = [
      { name: "Nullpointer Capital", kind: "fund", stages: %w[pre_seed seed],
        one_liner: "Invented fund. Demo data — not a real investor.",
        cheque: [ 150_000, 1_500_000 ] },
      { name: "Off-By-One Ventures", kind: "fund", stages: %w[seed series_a],
        one_liner: "Invented fund. Demo data — not a real investor.",
        cheque: [ 500_000, 4_000_000 ] },
      { name: "Yak Shaving Partners", kind: "fund", stages: %w[pre_seed],
        one_liner: "Invented fund. Demo data — not a real investor.",
        cheque: [ 50_000, 400_000 ] },
      { name: "Bikeshed Syndicate", kind: "angel_syndicate", stages: %w[pre_seed seed],
        one_liner: "Invented syndicate. Demo data — not a real investor.",
        cheque: [ 25_000, 250_000 ] },
      { name: "Heisenbug Accelerator", kind: "accelerator", stages: %w[pre_seed],
        one_liner: "Invented programme. Demo data — not a real investor.",
        cheque: [ 100_000, 100_000 ] },
      # Deliberately present and deliberately not rateable, so the "individual,
      # not a firm" path has something to render in development.
      { name: "Rubber Duck (angel)", kind: "angel", stages: %w[pre_seed],
        one_liner: "Invented individual angel. Demo data — and not rateable, by design.",
        cheque: [ 10_000, 50_000 ] }
    ].freeze

    RATING_BODIES = [
      "Four weeks from first meeting to a decision, and the diligence questions were specific enough to be useful on their own.",
      "Slow. Six weeks of silence after the second meeting, then a pass with no reason given.",
      "Straightforward terms, no surprises in the paperwork, and the lawyers did not need three rounds.",
      "Helpful with two customer introductions before deciding, which we did not expect at this stage.",
      "The process was clear but the term sheet arrived materially different from what was discussed verbally.",
      "Good meeting, honest pass, and they said why within a week. That is worth more than a slow maybe.",
      "Went quiet after the partner meeting. We found out it was a pass from someone else.",
      "Engaged with the technical detail rather than only the market size, which made the diligence worth the time."
    ].freeze

    def self.create_investor_ratings(random, cities, domain_tags, io)
      # Every demo person, not only the ones created on this run. The seed is
      # idempotent, so a second invocation creates no people — and taking the
      # return value of create_people would silently seed nothing at all.
      people = Person.where(demo_record: true).to_a
      return io.puts("  demo ratings: no people to attach them to") if people.empty?

      berlin = cities.find { |city| city.name == "Berlin" }
      projects = Project.where(demo_record: true).to_a
      investors = []

      DEMO_INVESTORS.each do |row|
        investor = Investor.find_or_initialize_by(slug: Investor.slugify(row[:name]))
        investor.assign_attributes(
          name: row[:name], kind: row[:kind], one_liner: row[:one_liner],
          stages: row[:stages], country: "Germany", hq_city: berlin,
          cheque_min_eur: row[:cheque].first, cheque_max_eur: row[:cheque].last,
          state: "published", curated: false, demo_record: true
        )
        investor.save!

        domain_tags.sample(2, random: random).each do |tag|
          investor.taggings.find_or_create_by!(tag: tag)
        end

        investors << investor
      end

      created = 0

      investors.select(&:rateable?).each_with_index do |investor, index|
        # A deliberate spread across the aggregate threshold, so both sides of
        # InvestorPresenter::MIN_RATINGS_FOR_AGGREGATE are visible in
        # development without anyone having to construct the case by hand:
        # some firms have enough accounts for an average, some have one or two
        # and must show the withheld state instead.
        count = [ 5, 4, 3, 2, 1 ][index] || 1

        people.sample(count, random: random).each do |author|
          next if InvestorRating.exists?(investor: investor, author: author)

          # Both halves, as everywhere else: the consent record is the evidence,
          # and the denormalised flag is what visibility actually reads. Setting
          # only the first would seed ratings nobody can see.
          Consent.record!(person: author, purpose: "investor_ratings", granted: true)
          author.update_columns(investor_ratings_listed: true)

          InvestorRating.create!(
            investor: investor,
            author: author,
            interaction_kind: InvestorRating::INTERACTION_KINDS.sample(random: random),
            interaction_at: Date.current - random.rand(30..900),
            project: projects.sample(random: random),
            overall: random.rand(2..5),
            responsiveness: random.rand(1..5),
            process_clarity: random.rand(2..5),
            terms_fairness: ([ nil ] + (1..5).to_a).sample(random: random),
            helpfulness_after: ([ nil ] + (1..5).to_a).sample(random: random),
            would_work_with_again: random.rand < 0.6,
            body: RATING_BODIES.sample(random: random),
            demo_record: true
          )

          created += 1
        end
      end

      io.puts "  demo investors: #{investors.size} synthetic firms, #{created} ratings"
    end

    def self.purge(io: $stdout)
      people = Person.where(demo_record: true)
      projects = Project.where(demo_record: true)

      person_ids = people.select(:id)
      project_ids = projects.select(:id)

      # Everything holding a foreign key to a person, in dependency order. This
      # list is easy to leave incomplete — the first version omitted
      # person_roles, identities and sessions, and the purge failed on a
      # constraint violation rather than silently leaving orphans.
      ProjectMembership.where(project_id: project_ids).delete_all
      ProjectMembership.where(person_id: person_ids).delete_all
      ProjectMembership.where(invited_by_id: person_ids).update_all(invited_by_id: nil)
      Tagging.where(taggable_type: "Project", taggable_id: project_ids).delete_all
      Tagging.where(taggable_type: "Person", taggable_id: person_ids).delete_all
      ContactRequest.where(sender_id: person_ids).delete_all
      ContactRequest.where(recipient_id: person_ids).delete_all
      ContactBlock.where(blocker_id: person_ids).delete_all
      ContactBlock.where(blocked_id: person_ids).delete_all
      SavedSearch.where(person_id: person_ids).delete_all
      DataExport.where(person_id: person_ids).delete_all
      DeletionRequest.where(person_id: person_ids).delete_all
      Consent.where(person_id: person_ids).delete_all
      Event.where(person_id: person_ids).delete_all
      PersonRole.where(person_id: person_ids).delete_all
      PersonRole.where(granted_by_id: person_ids).update_all(granted_by_id: nil)
      Identity.where(person_id: person_ids).delete_all
      Session.where(person_id: person_ids).delete_all
      Report.where(reporter_id: person_ids).update_all(reporter_id: nil)
      Report.where(handled_by_id: person_ids).update_all(handled_by_id: nil)
      Project.where(created_by_id: person_ids).update_all(created_by_id: nil)
      Project.where(deleted_by_id: person_ids).update_all(deleted_by_id: nil)
      ImportBatch.where(created_by_id: person_ids).update_all(created_by_id: nil)

      # Ratings go before their authors and before their subjects, and both
      # directions matter: a demo person may have rated a real curated firm (the
      # demo seed does not do this, but a developer clicking around will), and a
      # real account may have rated a demo firm.
      demo_investors = Investor.where(demo_record: true)
      InvestorRating.where(author_id: person_ids).delete_all
      InvestorRating.where(investor_id: demo_investors.select(:id)).delete_all
      InvestorListEntry.where(investor_id: demo_investors.select(:id)).delete_all
      Tagging.where(taggable_type: "Investor", taggable_id: demo_investors.select(:id)).delete_all
      Investor.where(proposed_by_id: person_ids).update_all(proposed_by_id: nil)
      InvestorList.where(curated_by_id: person_ids).update_all(curated_by_id: nil)

      project_count = projects.delete_all
      investor_count = demo_investors.delete_all
      person_count = people.delete_all

      io.puts "  removed #{person_count} demo people, #{project_count} demo projects " \
              "and #{investor_count} demo investors"
    end
  end
end
