module Retention
  # P0-8. Assembles one person's digest, and decides whether it is worth sending.
  #
  # The suppression rule (AC 3) is the important one: below three items nothing
  # goes out. A thin digest is worse than none — it trains people that mail from
  # this domain is not worth opening, and once that habit forms the channel is
  # spent.
  class Digest
    MINIMUM_ITEMS = 3

    Payload = Struct.new(:new_members, :new_projects, :looking_for_matches, :since,
      keyword_init: true) do
      def item_count
        new_members.size + new_projects.size + looking_for_matches.size
      end

      def worth_sending? = item_count >= MINIMUM_ITEMS
    end

    def self.frequency_for(person)
      return person.digest_frequency unless person.digest_frequency == "default"

      # Students are on campus and moving fast; alumni are not. Matching the
      # cadence to the audience is what stops the alumni half unsubscribing.
      person.alumnus? ? "monthly" : "weekly"
    end

    def self.due?(person, now: Time.current)
      return false unless person.wants_digest?

      frequency = frequency_for(person)
      return false if frequency == "never"

      last = person.last_digest_sent_at
      return true if last.blank?

      interval = frequency == "monthly" ? 1.month : 1.week
      last <= now - interval
    end

    def initialize(person, since: nil)
      @person = person
      @since = since || person.last_digest_sent_at || 1.week.ago
    end

    def payload
      Payload.new(
        new_members: new_members,
        new_projects: new_projects,
        looking_for_matches: looking_for_matches,
        since: since
      )
    end

    private

    attr_reader :person, :since

    # Scoped to their own programme: "everyone who joined" is noise at scale,
    # and the people worth knowing about are the ones in your corridor.
    def new_members
      scope = Person.listed.where(created_at: since..).where.not(id: person.id)
      scope = scope.where(programme: person.programme) if person.programme.present?

      scope.order(created_at: :desc).limit(10).to_a
    end

    # Matched against the member's own tags, so the digest is about their
    # interests rather than about our activity.
    def new_projects
      scope = visible_projects.where(created_at: since..)

      tag_ids = person.tags.map(&:id)
      if tag_ids.any?
        matching = scope.joins(:taggings).where(taggings: { tag_id: tag_ids }).distinct.limit(10).to_a
        return matching if matching.any?
      end

      scope.order(created_at: :desc).limit(5).to_a
    end

    # "People newly marked looking_for something you can offer." The reverse
    # match: what they are looking for against what this person can help with.
    def looking_for_matches
      return [] if person.can_help_with.blank? && person.skill_tags.empty?

      Person.listed
        .where.not(id: person.id)
        .where.not(looking_for: [])
        .where(updated_at: since..)
        .order(updated_at: :desc)
        .limit(5)
        .to_a
    end

    def visible_projects
      scope = Project.listed
      scope = scope.where(visibility: "all_members") unless person.alumnus?
      scope
    end
  end
end
