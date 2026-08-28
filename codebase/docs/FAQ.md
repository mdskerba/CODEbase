# CODEbase FAQ

Why things work the way they do. For *how* to do something, see
[HOW-TO.md](HOW-TO.md).

Sections: [For members](#for-members) · [For administrators](#for-administrators)
· [For the DPO and legal](#for-the-dpo-and-legal) ·
[For developers](#for-developers) · [About the project](#about-the-project)

---

## For members

### Why can't I see anyone's email address?

Because a directory that shows addresses becomes a mailing list, and then people
leave it. You can send someone a message through CODEbase; it reaches them, with
a link to your profile. If they want to reply, they reply by email and you see
their address then. That disclosure is theirs to make, not ours.

### Why can I only send five introductions a day?

Five a day and fifteen a week. It is enough for anyone with a real question and
not enough to run a campaign. The limit is counted in the database rather than
in a cache, so restarting the server does not hand anyone a fresh allowance.

### I set a field to hidden. Can people still find me by searching it?

No. This is the one we took most care over. Hidden fields are excluded from the
search index itself, not just from the page — so a search matching on your
hidden bio would not return you at all. Hiding a field at render time while
leaving it searchable would still disclose it, because the result set is itself
the disclosure.

There are two indexes per person: one holding fields visible to all members, one
adding your alumni-only fields. A hidden field is in neither.

### What does "alumni only" actually mean?

Only members whose status is alumnus can see that field. Current students
cannot, and neither can administrators — moderation is about acting on reports,
not about reading private fields.

### I don't want people to know I left without graduating.

There is a separate switch for that, next to the field: *"Don't show whether I'm
a student or an alumnus."* It is deliberately not one of the three visibility
levels, because this is about publishing a sensitive fact rather than choosing
an audience.

### What happens to my profile when I graduate?

Nothing, provided you link a personal email before your `@code.berlin` account
is deactivated. CODEbase will prompt you in your final semester. Your account
was never the Google account — Google is just one way of proving you are you.

If you have already lost your university account and never linked anything, you
are locked out, and there is no automated way back. Contact the administrator.

### If I delete my account, what happens to projects I worked on?

**The projects stay.** Your name is replaced with "Former member".

A project is the work of a team. One person leaving should not erase everyone
else's record of what they built together, and the archive is most of what makes
this directory worth having. This is written into the privacy notice rather than
buried, because it is the one consequence people would not guess.

Everything about *you* goes: profile, credentials, messages, consent records.

### Why is the digest off by default?

Because consent has to be actively given, and because a forced digest teaches
people to filter mail from this domain — which would also lose them the sign-in
emails. You turn it on in your privacy settings; you can also choose the
frequency, including never.

We suppress the digest entirely if there are fewer than three things to say. A
thin digest is worse than none.

### What is the difference between "skills" and "can help with"?

Skills are what you know. Can-help-with is what you are willing to be
interrupted about. They are not the same list, and conflating them is the most
common way a directory's search results become useless — everyone lists React,
nobody knows who will actually answer a question about it.

Can-help-with is the only coloured thing on a search result, on purpose.

---

## For administrators

### Someone reported a profile. What are my options?

Suspend, or resolve the report. Suspension removes the profile from search, ends
that member's live sessions immediately, and **deletes nothing**. It is
reversible.

Every action you take is written to `/admin/audit` with your name, the time and
your stated reason.

### Can I edit or delete the audit log?

No, and neither can anyone else. The table rejects `UPDATE` and `DELETE` at the
database level, not in Ruby — so it cannot be bypassed by `update_column`, by
`update_all`, or from a console session.

The single exception is severing the link to an actor who has erased their own
account, and even then the action, the reason and the actor's *name* are
preserved. A moderator being able to erase the record of their own decisions
would defeat the point of having a log.

### What happens if nobody runs `bin/jobs`?

Digests stop, saved-search alerts stop, freshness prompts stop being scheduled —
and, less obviously, **automatic erasure of dormant accounts stops**. That last
one is a GDPR retention obligation, not a feature. In production the job host is
separate from the web host for exactly this reason.

### How do I know whether this is working?

```bash
bin/rails metrics:leading ELIGIBLE_STUDENTS=457
bin/rails metrics:kill_criteria
```

The number to watch is contact-relay sends per search session. People searching
and not contacting anyone means the corpus is not useful yet, which is a content
problem rather than an interface one.

### When do we shut it down?

At month six, if profile creation is below 20%, or 90-day return is below 15%,
or the relay send rate is below 3%. Those thresholds were written down before
launch specifically so the decision would not be made by someone emotionally
invested in the answer.

`metrics:kill_criteria` prints a verdict rather than numbers to interpret. It
also distinguishes "not breached" from "no data", because a criterion nobody
measured has not passed.

---

## For the DPO and legal

### What is the legal basis?

Consent, Art. 6(1)(a), granular and per purpose. Not legitimate interest — for a
voluntary social directory that is a weak argument, and consent is cleanly
available here.

Three separate purposes: being listed, receiving introductions, and the digest.
Each is recorded with a timestamp, the policy version in force, IP and user
agent. Withdrawal is a new record, never an edit — the table rejects `UPDATE`.

### Does enrolment imply membership?

No. **No `people` row exists until someone has actively consented.** A first-time
Google sign-in proves who someone is and creates nothing; the verified claims sit
in the session until they choose what they are agreeing to. If they close the tab
instead, we have stored nothing.

### Is a DPIA required?

Probably not, and the screening is written down rather than skipped — see
`docs/gdpr/dpia-screening.md`. One trigger is partially met (students are in a
relationship of some dependency on the institution); EDPB guidance generally
treats two or more as indicating a DPIA is needed.

The residual risks identified during design, and what was done about each, are
in the same document. Screening out of a DPIA is not the same as having no
risks.

### Where does the data go?

Nowhere. There is no third-party analytics, no CDN, no external fonts, no map
tile service, no geocoding API. The map is a bundled basemap; the city list is a
CSV in the repository. `docs/gdpr/processors.md` lists both the processors we
will use and — more usefully — the ones we deliberately designed out.

The PRD's warning drove this: *"the boring ones are where this usually goes
wrong."*

### How does erasure reach backups?

Backups are retained 30 days and used only for disaster recovery, so an erased
person ages out of every backup within that window. Backups are not rewritten to
excise individuals — that would corrupt them for everyone else.

If a restore ever happens, erasures recorded since the backup was taken must be
re-applied, and the audit log is the source of truth for which. The procedure is
in `docs/gdpr/backup-and-erasure.md`, and it should be rehearsed once before
launch rather than assumed to work.

### What is the non-obvious interpretation you want us to look at?

Erasure anonymises shared records rather than cascading through them. Deleting a
person converts their project memberships to "Former member" and leaves the
project intact.

We think this is right — a project is joint work, and one member's Art. 17 right
does not extend to deleting other people's record of what they built — but it is
a judgement call, it is disclosed in the privacy notice, and it is the first
thing worth challenging.

### Is anything here final?

No. Every document in `docs/gdpr/` is a draft prepared for your review, headed
as such. The German privacy notice has not had a legal translation check, and
says so. Launch is blocked on your sign-off (G5).

---

## For developers

### Why Postgres full-text search instead of Elasticsearch or Algolia?

Because a search service is another processor in the Art. 30 register, another
AVV, and — for the hosted options — a third-country transfer of the entire
member corpus. Postgres does this well enough at this scale: p95 of 89ms on a
2,000-person corpus against a 500ms budget.

### Why not the `pg_search` gem?

Its `against:` model does not fit two viewer-dependent precomputed columns. The
hand-rolled query service is about 150 lines and the visibility partitioning is
explicit and testable, which matters more here than the convenience.

### Why `word_similarity` rather than `similarity`?

`similarity()` compares two whole strings, so a one-character typo in a tag
buried inside a long profile document scores near zero. The first implementation
used it and failed exactly that case. `word_similarity(query, document)` scores
the query against the best-matching substring, which is what "typo-tolerant on
names and tags" actually requires.

### Why is the schema format `:sql`?

`schema.rb` cannot represent triggers. With the Ruby format, `db:schema:load`
built a test database with none — and the specs asserting the audit log is
immutable **passed against a table where `UPDATE` simply succeeded**. The
guarantee was untested and would have shipped that way. Do not switch it back.

### Why is `@inertiajs/react` pinned below latest?

The 3.x client reads the initial page from a `<script data-page>` element;
`inertia_rails` 3.22 still renders the 2.x `<div id="app" data-page>` contract.
Pairing gem 3 with client 3 throws inside `createInertiaApp` before `resolve`
runs, and since nothing awaits that promise you get a blank page and an empty
console. Upgrade both together or neither.

### Why UUID primary keys?

Two reasons, and the choice had to be made once for everything. Taggings are
polymorphic and point at both people and projects, and a polymorphic association
cannot straddle bigint and uuid keys. And sequential ids in URLs would let any
signed-in member enumerate the whole directory and read off exact membership
counts.

### Why does `PersonPresenter` omit fields instead of returning null?

A null tells the client "they left it blank". An absent key tells it nothing. On
a small campus, "Ada has hidden her city" is itself information.

### Why is there only one place that serialises a Person?

So the visibility promise is checkable rather than aspirational: one place to
read, one spec file to trust, one place a leak could come from. Its spec walks
the full matrix exhaustively rather than sampling, because the failure mode is
one forgotten field.

### Why does the contact relay have no reply, no thread, no read receipt?

Because the PRD asked for it to be bad, and it was right to. An inbox brings a
moderation queue, a notification system, an abuse-reporting surface and a
read-state design — all disproportionate to v1. The conversation is supposed to
leave the platform. Resist improving this before the directory has proven
itself.

### Why do imported project members land as "pending"?

Story 17 does not stop applying because the attribution arrived in a
spreadsheet. Nobody is credited with work they have not confirmed.

---

## About the project

### What is this a copy of?

Y Combinator's Bookface, adapted. The PRD reconstructs Bookface from public
sources — nobody outside YC can see it — so the design decisions here are
informed by how it is described, not reverse-engineered from it.

### What was deliberately left out?

The forum (the real v2, and the highest-value Bookface surface), direct
messaging, office-hours booking, deals and a job board, any public web presence,
and staff/faculty accounts. Each is a non-goal in the PRD with a stated reason.

Of the P1 list, three were built — saved searches, bulk import, the map — and
three were not: "people also looked at", profile view counts, and
programme-aware skill defaults.

Endorsements were rejected rather than deferred. The PRD's reasoning: LinkedIn
endorsements are near-worthless, and a genuine vouching system creates status
hierarchy on a small campus.

### The PRD argued against building this. Why does it exist?

§2 makes two objections worth keeping in view: a directory alone has no reason
to be opened twice, and CODE's scale weakens the value proposition — 457
students in one building already have Slack and hallways.

Its own conclusion is that the differentiator is **the project archive plus
alumni reachability**, not people search. That shaped the build: the project
model outlives its members, the retention layer shipped in the main build rather
than as a fast-follow, and instrumentation went in before the features it
measures.

### What is still not done?

Three things, none of them code:

1. **DPO review.** A launch blocker (G5).
2. **OQ-1 to OQ-4.** University IT and legal own these. The architecture absorbs
   any answer without a migration.
3. **OQ-6 — the validation interviews.** The PRD says do not build if 8 of 12
   students cannot recall the problem. It was built anyway, on instruction. The
   interviews are still worth running, and better before launch than never.

### Who maintains it after the person who built it graduates?

That is OQ-4, and it is unresolved. The PRD is direct about the risk: *"Student-run
tools die at the founder's graduation."*

What exists is the groundwork rather than an answer — roles are a join table so
administrators can be added without a migration, every moderation action is
logged immutably so a handover is auditable, and this documentation exists so the
next person does not have to reconstruct the reasoning. The succession decision
itself is still a decision somebody has to make.
