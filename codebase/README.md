# CODEbase

A people-and-project directory for CODE University students and alumni, built
from `codebase-directory-prd.md`.

Rails 8.1 · Inertia + React 19 · Postgres 17 · Solid Queue. One deployable, no
Redis, no external services.

**[How to run and operate it](docs/HOW-TO.md)** · **[FAQ](docs/FAQ.md)** ·
**[Data protection](docs/gdpr/)**

---

## Read this before shipping it

Three things are outstanding, and none of them are code.

**1. The DPO has not reviewed this.** G5 makes that a launch blocker. Drafts are
in `docs/gdpr/` — Art. 30 record, DPIA screening, processor register, backup and
erasure procedure, and the privacy notice in English and German. They are drafts
prepared for review, not legal advice, and each says so.

The investor ratings raise the stakes on that review, and there is one question
in particular to put in front of the DPO: **a rated firm has no way of learning
that an entry about it exists.** Everything is behind authentication, so there
is no notification path to a non-member, and the contact address in the privacy
notice is the only channel a correction can arrive through. The re-screening in
`docs/gdpr/dpia-screening.md` records this as unresolved by design rather than
quietly mitigated.

**2. OQ-1 through OQ-4 are unresolved.** They belong to university IT and legal.
The architecture absorbs any answer without a migration:

| Question | How it is absorbed |
|---|---|
| **OQ-1** Do alumni keep Workspace access? | Dual credentials ship regardless. If accounts persist, the magic-link path is simply unused. If they die at graduation, the alumni cohort is already covered. |
| **OQ-2** Who is the data controller? | A config value consumed by the privacy notice and export templates. Every GDPR document has `[CONTROLLER]` where the answer goes. |
| **OQ-3** Is enrolment data available by API? | `Enrolment::Source` is an interface with `NullSource` wired in. A real feed drops in behind it. |
| **OQ-4** Who operates this in year two? | `person_roles` supports admin and moderator from day one, and `MODERATION_EMAIL` needs a real person behind it. The succession decision is still yours. |

**3. OQ-6 — the problem has not been validated with students.** The PRD is
blunt: "If 8 of 12 interviewed students cannot recall a recent instance of this
problem, do not build this." It has been built anyway, at your instruction. The
interviews are still worth doing, and it is better to do them before launch than
not at all.

---

## Kill criteria

Recorded here verbatim because §7 asks for them to be written down before
launch, "when you are not emotionally invested".

> If at month 6: profile creation is below 20%, **or** 90-day return is below
> 15%, **or** contact-relay send rate is below 3% — stop feature work and either
> pivot toward the project archive or shut it down. Directories that limp along
> consume maintenance and credibility indefinitely; a clean shutdown is a better
> outcome than a zombie.

Check them with real numbers rather than impressions:

```bash
bin/rails metrics:kill_criteria ELIGIBLE_STUDENTS=457
```

### And one for the investor ratings specifically

> If at month 6 fewer than 15 investors carry a publishable aggregate — three or
> more first-hand accounts — remove the feature.

A reputation system with thin coverage is worse than none, because a founder
reads the four firms that happen to be there as the shape of the market rather
than as the shape of who happened to write something. `Metrics::Leading`
reports this as `investor_coverage`, counting firms rather than ratings on
purpose: ten ratings spread across ten firms is ten unanswerable single opinions
and zero coverage.

---

## Running it

Prerequisites: [mise](https://mise.jdx.dev), Postgres 17, Node 24.

```bash
brew install mise postgresql@17 vips && brew services start postgresql@17
```

Then:

```bash
mise install && bundle install && npm install
bin/rails db:prepare && bin/rails db:seed
bin/rails db:demo:seed
bin/rails db:demo:accounts
bin/dev
```

`db:seed` loads the shared vocabulary (semesters, ~340 curated tags, 266
cities, and ~28 curated investors — public facts about real firms, and never a
rating against one). `db:demo:seed` adds ~120 synthetic people and ~90 projects so the
directory is not empty — every row is flagged `demo_record` and
`bin/rails db:demo:purge` removes them. `db:demo:accounts` adds three accounts
you can actually sign in as; it also prints ready-to-paste magic links.

| Address | Who |
| --- | --- |
| `member@codebase.test` | Current student, plain member |
| `alumnus@codebase.test` | Graduated, for alumni-only visibility paths |
| `admin@codebase.test` | Reaches `/admin/reports` and the audit log |

### Signing in

Google OAuth is off until `GOOGLE_CLIENT_ID` and `GOOGLE_CLIENT_SECRET` are set.
Until then, and in development generally, use the dev switch at
**`/dev/sign-in`** to sign in as any seeded member. That route is only drawn in
development, and the controller refuses to act outside it — two independent
guards, with a spec asserting both.

Magic-link sign-in works with no configuration at all, but only for an address
with an `Identity` — the demo people have none, so use one of the
`db:demo:accounts` addresses above. Requesting a link for an unknown address is
silently a no-op on purpose: the response must not reveal who has an account.
Mail is captured locally and browsable at **`/dev/mails`**; nothing leaves the
machine, so no real inbox ever receives a development sign-in link.

### Background jobs

```bash
bin/jobs
```

Runs the digest, the freshness prompts, saved-search alerts, and the automatic
erasure of dormant accounts. In production this is a separate host — if it is
not running, GDPR retention obligations quietly stop being met.

---

## Tests

```bash
bundle exec rspec        # 536 examples
npx vitest run           # component tests
npx tsc --noEmit         # types
```

The performance gate is excluded by default because it seeds a 2,000-person
corpus:

```bash
RUN_PERFORMANCE_SPECS=1 bundle exec rspec spec/performance
```

P0-4 AC 1 asks for p95 under 500ms at that scale. Measured: **98ms** text,
**108ms** faceted, **213ms** combined, **81ms** empty.

### The specs worth reading first

If you change anything near these, read the spec before the implementation:

| File | What it protects |
|---|---|
| `spec/presenters/person_presenter_spec.rb` | The visibility chokepoint. Walks the full matrix exhaustively rather than sampling, because the failure mode is one forgotten field. |
| `spec/services/search/document_builder_spec.rb` | That a hidden field is genuinely unsearchable, not merely unrendered. |
| `spec/services/auth/google_id_token_spec.rb` | That membership is decided by the verified `hd` claim and never by the email claim. |
| `spec/requests/auth_wall_spec.rb` | Issues a real unauthenticated request to every route and holds the public set to an explicit list. |
| `spec/models/admin_audit_event_spec.rb` | That the audit log is immutable in the database, not just in Ruby. |
| `spec/presenters/investor_presenter_spec.rb` | The rating threshold, walked at every count across the boundary rather than sampled, because the failure mode is one forgotten branch. |
| `spec/models/investor_rating_spec.rb` | That a natural person cannot be rated — asserted against the database, since that is the layer nothing bypasses. |

---

## Things that will bite you

Each of these cost real time to find.

**`@inertiajs/react` is pinned to 2.x, not "latest".** The 3.x client reads the
initial page from a `<script data-page>` element; `inertia_rails` 3.22 still
renders the 2.x `<div id="app" data-page>` contract. Pairing gem 3 with client 3
throws inside `createInertiaApp` before `resolve` runs, and because that promise
is never awaited you get a blank page with an empty console. Upgrade both
together or neither.

**Tailwind v4 does not scan `.erb`.** Classes used only in a Rails view are
silently dropped. `app/frontend/styles/application.css` declares `@source` for
views and helpers explicitly.

**The schema format is `:sql`, and must stay that way.** `schema.rb` cannot
represent triggers. With the Ruby format, `db:schema:load` built a test database
with none — and the specs asserting the audit log is immutable passed against a
table where `UPDATE` simply succeeded.

**Component tests are excluded from the client bundle by a glob negation.** An
unfiltered `import.meta.glob` sweeps `*.test.tsx` into the build, so Vitest's
`vi.mock` runs in the browser and throws before any page renders.

**Use the mise shims directory, not `mise exec`.** `mise exec` resolves `ruby`
for itself but does not put it on `PATH`, so `bin/rails`'s `#!/usr/bin/env ruby`
falls through to macOS's Ruby 2.6.

---

## Design decisions worth knowing

**Search is partitioned by visibility.** People carry two `tsvector` documents —
one containing fields visible to all members, one adding alumni-only fields. A
hidden field is in neither, so it cannot be found by matching against it. Hiding
a field at render time while leaving it in the index still discloses it: the
result set is the disclosure.

**Erasure anonymises rather than cascades.** Deleting a person turns their
project memberships into "Former member" and leaves the project. A project is
joint work, and one member's right to erasure does not extend to deleting other
people's record of what they built. This is the non-obvious interpretation the
PRD asks to be documented — it is in the privacy notice.

**Investor ratings are about firms, and the database is what enforces it.** A
rating of an identified natural person who is not a member would remove the only
legal basis this application uses and land it among the rating portals the
Berlin authority treats as needing a DPIA. So funds, accelerators and syndicates
are rateable; individual angels are listed and are not. That rule lives in a
composite foreign key from `investor_ratings` to `(investors.id,
investors.rateable)`, not in a controller — the distinction is the entire
argument for the feature, and it should not depend on anyone remembering it.

**No aggregate appears below three ratings.** Not a rounded average, not a star
count, not a partial one with a caveat — the key is absent from the payload.
One account of one firm is an experience; a mean over it is that experience
wearing the authority of a number, aimed at somebody who has no account here and
cannot reply. `InvestorPresenter::MIN_RATINGS_FOR_AGGREGATE`, and
`spec/presenters/investor_presenter_spec.rb` walks every count across the
boundary rather than sampling.

**Erasure deletes ratings but anonymises project credits.** These look
inconsistent and are not. A project is joint work others have a stake in; a
rating is one person's account of something that happened to them, and free text
saying "they passed on my thesis project" cannot be anonymised on a campus this
size. Both privacy notices spell the difference out, because a reader would
otherwise reasonably assume the two behave alike.

**The contact relay is deliberately bad.** One message, no thread, no delivery
state. The conversation is meant to leave the platform so that v1 does not
acquire an inbox, a moderation queue and a notification system. Resist improving
it before the directory has proven itself.

**Nothing is loaded from a third party.** No analytics, no CDN, no webfonts, no
map tiles, no geocoder. The map is a bundled TopoJSON basemap projected with
`d3-geo`; the city list is a committed CSV. Verified in the browser: every
request goes to our own origin.

**Requiredness resolves a conflict in the PRD.** P0-2 marks headline, programme
and cohort required; P0-5 AC 5 requires that skipping onboarding still leaves a
valid searchable profile. Both cannot hold with `NOT NULL`. Only `full_name` and
`status` are enforced; the rest feed the completeness score and demote a profile
in search ranking when absent.

---

## Deploying

`config/deploy.yml` is a Kamal 2 configuration with every host left as an
obvious placeholder. It is not runnable as-is, on purpose: the host is a
data-protection decision, not a technical one, and `docs/gdpr/processors.md` has
the checklist that comes first.
