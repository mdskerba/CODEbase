module Privacy
  # GDPR Art. 17. Erasure ANONYMISES shared records rather than cascading
  # through them (P0-9).
  #
  # "Deleting a person anonymises their project memberships to 'Former member'
  # rather than cascade-deleting shared project records. Document this in the
  # privacy notice, since it is a defensible but non-obvious interpretation."
  #
  # The reasoning: a project is joint work. One member's right to erasure does
  # not extend to deleting the record of what a team built, and the other
  # members have their own interest in that record. So the person goes, their
  # link to the work goes, and the work stays with an unattributable placeholder.
  #
  # M8 adds the request/confirmation flow and the audit entry around this; this
  # is the operation itself.
  class Eraser
    def initialize(person)
      @person = person
    end

    def call
      Person.transaction do
        anonymise_project_memberships
        erase_investor_ratings
        drop_credentials_and_state
        person.destroy!
      end

      true
    end

    private

    attr_reader :person

    # Keep the row, lose the link. The project's credit list still shows that
    # someone was there, which is honest about the shape of the team without
    # naming anyone.
    def anonymise_project_memberships
      person.project_memberships.confirmed.find_each do |membership|
        membership.update!(
          person_id: nil,
          anonymised_label: ProjectMembership::ANONYMISED_LABEL,
          invited_by_id: nil
        )
      end

      # Unconfirmed and declined memberships are not credits and carry no
      # archive value, so they simply go.
      person.project_memberships.where.not(state: "confirmed").destroy_all

      # An invitation this person sent to someone else outlives them, but the
      # pointer back to them does not.
      ProjectMembership.where(invited_by_id: person.id).update_all(invited_by_id: nil)

      # A project they created stays; the authorship pointer is cleared.
      Project.where(created_by_id: person.id).update_all(created_by_id: nil)
      Project.where(deleted_by_id: person.id).update_all(deleted_by_id: nil)
    end

    # A DELIBERATE DIVERGENCE from the rule above, and the reasoning matters.
    #
    # Project memberships are anonymised rather than deleted because a project
    # is joint work: other members have their own interest in the record of what
    # the team built, and one person's Art. 17 request does not reach it.
    #
    # That argument does not carry over to a rating. A rating is one person's
    # expression about a third party, and no other member has a competing claim
    # on it. Nor would anonymising it work: a rating whose body reads "they
    # passed on my climate-tech thesis project in SS26" names its author to
    # anyone who was there, and an anonymisation that does not anonymise is
    # worse than a deletion because it looks like compliance.
    #
    # So ratings go. Both privacy notices say so explicitly, next to the
    # project-membership rule, because the two behaviours differ and a reader
    # will reasonably assume they do not.
    def erase_investor_ratings
      person.investor_ratings.destroy_all

      # An investor entry this person proposed stays — it is a factual record of
      # a firm, not a statement about anyone — but the pointer back to them does
      # not, exactly as with a project they created.
      Investor.where(proposed_by_id: person.id).update_all(proposed_by_id: nil)
      InvestorList.where(curated_by_id: person.id).update_all(curated_by_id: nil)
    end

    def drop_credentials_and_state
      Auth::SessionManager.revoke_all_for(person)

      person.identities.destroy_all
      person.sessions.destroy_all
      person.taggings.destroy_all

      # Consent records are themselves personal data, so they go too. This is
      # why the append-only trigger blocks UPDATE but not DELETE.
      #
      # delete_all, not destroy_all: Consent#readonly? guards the model against
      # accidental rewrites, and Rails' readonly? blocks destroy as well as
      # update. Going straight to SQL is correct here — the database is the
      # thing enforcing the real rule, and it permits exactly this.
      Consent.where(person_id: person.id).delete_all

      person.person_roles.destroy_all
    end
  end
end
