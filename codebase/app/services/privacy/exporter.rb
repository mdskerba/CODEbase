module Privacy
  # GDPR Art. 15, self-service (P0-9 AC 3).
  #
  # Two formats on purpose: JSON because Art. 20 wants a "structured, commonly
  # used and machine-readable format", and a readable HTML version because most
  # people asking what a system holds about them cannot read JSON, and an export
  # they cannot understand does not really answer the question.
  #
  # Everything is included, including the fields the member has hidden from
  # other people — this is their own copy, and the visibility rules are about
  # other viewers, not about them.
  class Exporter
    def initialize(person)
      @person = person
    end

    def as_json
      {
        exported_at: Time.current.iso8601,
        notice: "Everything CODEbase holds about you, including fields hidden from other members.",
        profile: profile,
        account: account,
        consents: consents,
        skills: skills,
        projects: projects,
        investor_ratings: investor_ratings,
        contact_requests_sent: contact_requests_sent,
        contact_requests_received: contact_requests_received,
        blocks: blocks,
        activity: activity
      }
    end

    def to_json_file
      JSON.pretty_generate(as_json)
    end

    private

    attr_reader :person

    def profile
      {
        full_name: person.full_name,
        pronouns: person.pronouns,
        headline: person.headline,
        bio: person.bio,
        programme: person.programme,
        cohort: person.cohort&.code,
        graduation_semester: person.graduation_semester&.code,
        status: person.status,
        status_source: person.status_source,
        status_hidden: person.status_hidden,
        city: person.city&.label,
        country: person.country,
        current_role: {
          title: person.current_role_title,
          organisation: person.current_role_org,
          url: person.current_role_org_url,
          since: person.current_role_since
        }.compact.presence,
        can_help_with: person.can_help_with,
        looking_for: person.looking_for,
        links: person.links,
        # Included because it is theirs. It is never shown to anyone else.
        contact_email: person.contact_email,
        field_visibility: person.field_visibility,
        profile_completeness: person.completeness,
        created_at: person.created_at&.iso8601,
        last_confirmed_at: person.freshness_confirmed_at&.iso8601
      }
    end

    def account
      {
        credentials: person.identities.map do |identity|
          {
            provider: identity.provider,
            email: identity.email,
            hosted_domain: identity.hosted_domain,
            verified_at: identity.email_verified_at&.iso8601,
            last_used_at: identity.last_used_at&.iso8601
          }
        end,
        roles: person.roles,
        digest_frequency: Retention::Digest.frequency_for(person),
        inbound_contact_enabled: person.inbound_contact_enabled,
        investor_ratings_published: person.investor_ratings_listed,
        # Deliberately no session tokens: we hold only digests of those, and
        # printing them would be handing out live credentials.
        active_sessions: person.sessions.active.count
      }
    end

    def consents
      person.consents.order(:recorded_at).map do |consent|
        {
          purpose: consent.purpose,
          granted: consent.granted,
          recorded_at: consent.recorded_at.iso8601,
          policy_version: consent.policy_version
        }
      end
    end

    def skills
      person.tags.map { |tag| { label: tag.label, kind: tag.kind } }
    end

    def projects
      person.project_memberships.includes(:project).map do |membership|
        {
          title: membership.project.title,
          role: membership.role,
          state: membership.state,
          one_liner: membership.project.one_liner
        }
      end
    end

    # What this member wrote about investors. Theirs, and included in full —
    # including entries they have withdrawn and entries a moderator has hidden,
    # because a takedown they cannot read is one they cannot contest.
    def investor_ratings
      person.investor_ratings.includes(:investor, :project).order(:interaction_at).map do |rating|
        {
          investor: rating.investor.name,
          interaction: rating.interaction_kind,
          interaction_at: rating.interaction_at&.iso8601,
          project: rating.project&.title,
          scores: rating.axis_scores.to_h { |score| [ score[:axis], score[:value] ] },
          would_work_with_again: rating.would_work_with_again,
          body: rating.body,
          state: rating.state,
          moderation_note: rating.moderation_note,
          written_at: rating.created_at&.iso8601
        }.compact
      end
    end

    # The message bodies are included; the recipient's address is not. It is
    # not the sender's data to receive, and P0-6 promised the recipient it
    # would never be disclosed.
    def contact_requests_sent
      person.sent_contact_requests.order(:sent_at).map do |request|
        { to: request.recipient.full_name, body: request.body, sent_at: request.sent_at.iso8601 }
      end
    end

    def contact_requests_received
      person.received_contact_requests.order(:sent_at).map do |request|
        { from: request.sender.full_name, body: request.body, received_at: request.sent_at.iso8601 }
      end
    end

    def blocks
      person.contact_blocks.map { |block| { blocked: block.blocked.full_name } }
    end

    def activity
      Event.where(person: person).group(:name).count
    end
  end
end
