# Record of processing activities (Art. 30)

> Draft for DPO review. Not legal advice.
> Policy version: see `PrivacyPolicy::CURRENT_VERSION`.

## Controller

| Field | Value |
|---|---|
| Controller | `[CONTROLLER — unresolved, see OQ-2]` |
| Contact | `[DPO CONTACT]` |
| Supervisory authority | Berliner Beauftragte für Datenschutz und Informationsfreiheit |

## Processing activity: members' directory

**Purpose.** To let CODE University students and alumni find each other and
each other's project work, and to make contact possible without disclosing
email addresses.

**Legal basis.** Consent, Art. 6(1)(a). Granular and recorded per purpose, with
a timestamp and the version of the privacy notice in force. Withdrawable per
purpose at any time from the member's own settings.

Legitimate interest was considered and rejected. For a voluntary social
directory it is a weak argument, and consent is cleanly available.

**Categories of data subject.** Current students and alumni of CODE University
who have voluntarily created a profile. Staff, faculty and partner companies
are out of scope (NG7).

**Categories of personal data.**

| Category | Fields | Required? |
|---|---|---|
| Identity | Name, pronouns (free text, optional) | Name only |
| Institutional | Programme, cohort, graduation semester, status | No |
| Profile | Headline, biography, city/country, current role, skills, "can help with", "looking for", links, photo | No |
| Contact | Contact email address (used only by the relay; never displayed) | Yes |
| Credentials | Google account identifier and verified hosted domain; linked personal email | At least one |
| Activity | Project memberships, introductions sent and received, blocks |  |
| Consent | One record per purpose per change, with timestamp, policy version, IP and user agent |  |
| Technical | Session records (hashed tokens only), last-seen timestamp, first-party usage events |  |

**Special categories (Art. 9).** None collected. No health, ethnicity,
religion, political opinion, trade union membership, biometric or sexual
orientation data. Pronouns are deliberately optional free text and are never a
required or enumerated field, so the schema does not invite inference.

**Recipients.** Other signed-in members, subject to each member's per-field
visibility settings. No public access — the entire application is behind
authentication and served with `noindex, nofollow, noarchive`.

**Third-country transfers.** None. See `processors.md`.

**Retention.**

| Data | Retention |
|---|---|
| Profile | Until consent is withdrawn or the account is erased |
| Dormant accounts | Re-consent prompt after 36 months of no sign-in; erased 90 days later if unanswered |
| Consent records | Life of the account; deleted with it |
| Sessions | 30 days from last activity |
| Introductions | Life of the account |
| Administrator audit log | Retained indefinitely; the actor link is severed on erasure but the decision and the actor's name remain |
| Backups | 30 days — see `backup-and-erasure.md` |

**Security measures.**

- Contact email addresses and identity email addresses encrypted at rest
  (Active Record Encryption; identity emails deterministic so sign-in can look
  them up).
- Session tokens stored only as SHA-256 digests; a database leak yields no
  usable session cookies.
- Server-side session revocation on logout, suspension and erasure.
- Membership decided by the verified Google `hd` claim rather than by the email
  claim, so a personal account cannot impersonate an institutional one.
- Consent records append-only against UPDATE, enforced by a database trigger.
- Administrator audit log immutable, enforced by a database trigger. The only
  permitted change is severing the pointer to an erased actor.
- Rate limits on introductions (5/day, 15/week) and on sign-in link requests.
- Hidden profile fields excluded from the search index entirely, so they cannot
  be discovered by matching against them.

**Data subject rights.** Art. 15 export (JSON and human-readable HTML) and
Art. 17 erasure are both self-service, without administrator involvement.
Art. 16 rectification is ordinary profile editing. Art. 21 objection and Art. 7(3)
withdrawal are the per-purpose consent switches.

## Processing activity: investor experience ratings

**Purpose.** To let members who have raised, or tried to raise, money record
what happened with a given investor, so the next founder at the university does
not start from nothing. The knowledge otherwise leaves with the cohort.

**The scoping decision that defines this activity.** Ratings attach to
**investment firms** — funds, syndicates, accelerators, family offices,
corporate venture arms, grant bodies. They never attach to a natural person.

This was decided at the schema level, not the application level. Individual
angel investors are listed in the database as a matter of fact but carry
`rateable = false`, and `investor_ratings` holds a composite foreign key against
`(investors.id, investors.rateable)` so that a rating against a natural person
cannot be written by any code path, console session or future migration.

The reason is that the alternative changes the legal analysis completely. An
opinion published about an identified natural person who is not a member is
personal data about someone who has not consented, cannot be asked to, and has
no account through which to exercise any right — leaving legitimate interest as
the only available basis, requiring an Art. 14 notice to every rated individual,
and placing the processing among the rating portals the German DSK list treats
as DPIA-requiring. A legal person is outside the material scope of the GDPR
(Recital 14), so none of this arises.

**Legal basis.** Consent, Art. 6(1)(a), as a separate purpose
(`investor_ratings`). Requested at the point of writing a first rating rather
than at onboarding: agreeing to appear in a directory is not agreeing to publish
attributed opinions under one's own name, and a member who never raises money is
never asked. Withdrawal hides every rating by that member in the same request.

**Categories of data subject.** Members who choose to write a rating. The firms
rated are legal persons and are not data subjects.

**Categories of personal data.**

| Category | Fields |
|---|---|
| Authorship | The member's identity, shown with every rating they publish. Ratings are attributed by design |
| Account of an interaction | Which firm, what happened (pitched / raised / passed / term sheet withdrawn / advised / intro only), the month it happened, optionally which of the author's own projects it concerned |
| Assessment | An overall score and up to four optional scores, and free text |
| Moderation | The state of the entry and, if hidden, the reason — which is shown to the author |

**The residual risk, and the mitigation.** Free text can name an individual
partner, which would make that passage personal data about a person who is not a
data subject of this activity and has no way to answer it. No column type
prevents this. It is addressed by (a) explicit guidance in the composing form at
the moment of writing, (b) the existing report route, which any member can use
against any rating, and (c) a moderator's ability to hide an entry, which
requires a stated reason and writes an immutable audit entry. Automated name
detection was considered and rejected as unreliable in both directions.

**Recipients.** Other signed-in members. As with everything else here, there is
no public access and no third-party recipient.

**Precision measure.** No average, score or aggregate of any kind is computed or
transmitted below three published ratings for a firm. Individual ratings are
still shown — they are attributed and self-evidently one account — but a mean
over one or two carries an authority the underlying data does not support, and
is the form in which an unfair entry does the most damage to a firm that cannot
reply.

**Retention.** Life of the account. Ratings are **deleted** on erasure rather
than anonymised — the opposite of the project-membership rule, because a rating
is the author's own expression rather than joint work, and because free text
describing the author's own project cannot be meaningfully anonymised. Both
privacy notices state the divergence explicitly.

**Third-country transfers.** None.
