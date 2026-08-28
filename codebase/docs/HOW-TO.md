# How to run and operate CODEbase

Task-oriented. If you are looking for *why* something works the way it does,
that is [FAQ.md](FAQ.md).

---

## Contents

- [First run](#first-run)
- [Everyday development](#everyday-development)
- [Signing in](#signing-in)
- [Making someone an administrator](#making-someone-an-administrator)
- [Seeding the archive before launch](#seeding-the-archive-before-launch)
- [Handling a report](#handling-a-report)
- [Answering a data request](#answering-a-data-request)
- [Reading the metrics](#reading-the-metrics)
- [Turning on Google sign-in](#turning-on-google-sign-in)
- [Turning on real email](#turning-on-real-email)
- [Deploying](#deploying)
- [When something breaks](#when-something-breaks)

---

## First run

```bash
brew install mise postgresql@17 vips
brew services start postgresql@17
```

Then, from `codebase/`:

```bash
mise install
bundle install
npm install
bin/rails db:prepare
bin/rails db:seed          # semesters, ~340 curated tags, 266 cities
bin/rails db:demo:seed     # ~120 synthetic people, ~90 projects
bin/rails db:demo:accounts # 3 accounts you can sign in as, + magic links
bin/dev
```

Open <http://localhost:3000>. You will be redirected to sign-in, because
everything is behind auth. Go to **`/dev/sign-in`** and pick anyone.

> **PATH note.** Use the mise *shims* directory, not `mise exec`. `mise exec`
> resolves `ruby` for itself but does not put it on `PATH`, so `bin/rails`'s
> `#!/usr/bin/env ruby` silently falls through to macOS's Ruby 2.6 and you get a
> baffling Gemfile parse error.
>
> ```bash
> export PATH="$HOME/.local/share/mise/shims:$PATH"
> ```

---

## Everyday development

```bash
bin/dev                    # Rails + Vite
bin/jobs                   # background jobs — needed for digests, alerts, erasure
```

Tests:

```bash
bundle exec rspec          # 436 examples
npx vitest run             # React components
npx tsc --noEmit           # types
bundle exec rubocop        # style
```

The performance gate is excluded by default because it seeds 2,000 people:

```bash
RUN_PERFORMANCE_SPECS=1 bundle exec rspec spec/performance
```

Captured outbound mail is browsable at **`/dev/mails`**. Nothing leaves the
machine in development.

---

## Signing in

There are three routes, and they exist for different reasons.

| Route | When | Needs |
|---|---|---|
| `/dev/sign-in` | Development only | Nothing |
| Magic link | Alumni, anyone without a Workspace account | Working email |
| Google | Current students, one click | `GOOGLE_CLIENT_ID` + `GOOGLE_CLIENT_SECRET` |

The dev switch is drawn only in development *and* the controller refuses to act
outside it. Two independent guards, both spec'd.

To test the magic link locally: run `bin/rails db:demo:accounts`, enter one of
the `@codebase.test` addresses it prints, then open `/dev/mails` and click the
link. (Or skip the form and paste one of the links the task prints.)

The 120 people from `db:demo:seed` have no `Identity`, so no address of theirs
works. Neither does your own, until you link it — requesting a link for an
address with no account is deliberately a silent no-op, so the form cannot be
used to ask "is this person a member?". You get the same "check your email"
either way, and nothing is sent.

To sign in as yourself rather than as Testy Admin:

```bash
bin/rails "db:demo:link[you@code.berlin,Your Name]"
```

That creates a Person with your address on an `email_link` identity, grants
admin and moderator, and prints a magic link. The address is passed as an
argument and never committed — it lives in your local database only. The account
is not flagged `demo_record`, so `db:demo:purge` will not delete it out from
under you.

---

## Making someone an administrator

There is no UI for this on purpose — granting yourself moderation powers should
require deliberate access to the server.

```bash
bin/rails runner 'Person.find_by(full_name: "Ada Lovelace").grant_role!("admin")'
```

Roles are `member`, `admin`, `moderator`, plus `staff`, `faculty`, `mentor` and
`partner` reserved for P2-2. Moderators see `/admin/reports`; only admins see
`/admin/audit`.

To revoke:

```bash
bin/rails runner 'Person.find_by(full_name: "Ada Lovelace").revoke_role!("admin")'
```

---

## Seeding the archive before launch

This is Phase 0 work, and the PRD is blunt about why it matters: *"A directory
that launches empty does not recover."*

### From a spreadsheet

Prepare a CSV with these columns (`import_key`, `title`, `one_liner` required):

```csv
import_key,title,one_liner,type,status,start_semester,tech_tags,domain_tags,repo,members
thesis-2022,Thesis Finder,Find prior theses by topic,study_project,shipped,WS22,React;PostgreSQL,Education and EdTech,https://github.com/x/y,Ada Lovelace;Grace Hopper
```

`bin/rails import:template` prints that header row.

```bash
bin/rails "import:csv[projects.csv,you@code.berlin]"
```

The second argument is optional and attributes the imported projects to you;
omit it to import unattributed. An address with no account aborts rather than
importing 200 projects credited to nobody.

**It is idempotent.** Re-running the same file with corrections updates rather
than duplicating, keyed on `import_key`. Run it, read the errors, fix the file,
run it again — that is the intended workflow.

Errors are per row, so one bad line does not sink the file. The task prints
them, and past runs are in:

```bash
bin/rails import:history
```

Members named in the CSV are added as **pending**, never confirmed. They confirm
the credit themselves.

### From GitHub

Put one repository per line in a file — `owner/repo` or a full GitHub URL, both
work:

```bash
bin/rails "import:github[repos.txt,you@code.berlin]"
```

This is the only outbound third-party call in the application. It is
admin-initiated, sends nothing but repository names you typed, and reads public
metadata. The CSV route is the recommended one.

Imported repositories land as **dormant**, not active. A repository existing is
not evidence anyone is still running it, and a directory full of "active"
projects nobody is really working on is worse than one that admits it. Whoever
owns the project can set it to active themselves — a re-import will not undo
that.

### Removing the demo content

```bash
bin/rails db:demo:purge
```

Removes everything flagged `demo_record`. Real members are untouched.

---

## Handling a report

Reports arrive by email at `MODERATION_EMAIL` and appear at `/admin/reports`.

**Suspending** removes a profile from search, ends its live sessions, and
deletes nothing. It is reversible.

```
/admin/reports → Suspend → give a reason (it goes in the audit log)
```

Every administrator action is written to `/admin/audit`, which is immutable at
the database level — there is no edit or delete in the UI because there is none
in the database either.

If you need to erase an account on someone's behalf rather than suspend it, do
it deliberately and record why:

```bash
bin/rails runner '
  person = Person.find_by(full_name: "Name Here")
  AdminAuditEvent.record!(action: AdminAuditEvent::ERASE_ACCOUNT, actor: nil,
    target: person, reason: "Written request from the member, ticket #123")
  Privacy::Eraser.new(person).call
'
```

---

## Answering a data request

Members can do both of these themselves at `/settings/privacy`, which is the
point — the PRD requires "without administrator involvement".

If someone asks you directly anyway:

**Art. 15 (access).** Point them at `/settings/privacy` → *Download as JSON* or
*View as a page*. The export includes fields they have hidden from other
members, because that copy is theirs.

**Art. 17 (erasure).** Point them at the same page → *Start deleting my
account*. They confirm by email, and then it is permanent.

Warn them about the one non-obvious consequence: **projects they worked on stay
in the archive** with their name replaced by "Former member". This is in the
privacy notice, and it is the interpretation the DPO should look at first.

**Art. 16 (rectification)** is just editing their profile.

---

## Reading the metrics

```bash
bin/rails metrics:leading ELIGIBLE_STUDENTS=457    # weeks 1–8
bin/rails metrics:lagging                          # months 3–12
bin/rails metrics:kill_criteria ELIGIBLE_STUDENTS=457
```

The one to watch early is **contact-relay sends per search session**. The PRD
calls it the key funnel step: searching without contacting means the results are
not useful, and that is a content problem no amount of interface work fixes.

At month six, run `kill_criteria` and believe the answer. It prints a verdict
rather than numbers to interpret, because the whole reason for writing the
thresholds down in advance was to remove the wriggle room at the moment of
decision. Note that it distinguishes "not breached" from "no data" — a criterion
with no data behind it has not passed.

---

## Turning on Google sign-in

1. In the Google Cloud console, create an **OAuth 2.0 Client ID** (Web
   application) under the university's Workspace organisation.
2. Authorised redirect URI: `https://YOUR-HOST/auth/google_oauth2/callback`
3. Set `GOOGLE_CLIENT_ID` and `GOOGLE_CLIENT_SECRET`.

Restart. The button appears on the sign-in page by itself — the page checks
whether credentials are configured.

The `hd` restriction is enforced **server-side** against the ID token, not by
the request parameter. Setting `ALLOWED_HOSTED_DOMAIN` changes which domain is
accepted; it does not change the fact that the check happens.

---

## Turning on real email

Nothing sends until Scaleway TEM credentials exist. This is deliberate: rather
than falling back to a delivery method that discards mail, the app raises and
names the variables that would fix it.

```bash
SCALEWAY_TEM_USERNAME=...
SCALEWAY_TEM_PASSWORD=...
```

**Sign an AVV with Scaleway first.** See `docs/gdpr/processors.md`.

---

## Deploying

`config/deploy.yml` is a Kamal 2 configuration with every host left as a visible
placeholder. It will not run as-is, on purpose.

The order that matters:

1. **Resolve OQ-2** — who is the data controller? Not a technical question, and
   it determines who signs everything below.
2. **Provision an EU host.** Hetzner (DE), Scaleway (FR), OVH (FR). P0-9 is
   unambiguous about this.
3. **Sign the AVVs** — host and email provider. Checklist in
   `docs/gdpr/processors.md`.
4. **Get DPO sign-off.** G5 makes this a launch blocker, not a formality.
5. Fill in the placeholders in `config/deploy.yml`, then:

```bash
kamal setup
```

Run the job host separately. If `bin/jobs` is not running, the digest stops, the
freshness prompts stop, and — quietly — so does the automatic erasure of dormant
accounts, which is a GDPR retention obligation rather than a feature.

---

## When something breaks

**Blank page, empty console.** Almost always the Inertia version pairing.
`@inertiajs/react` must stay on 2.x while `inertia_rails` is on 3.x — they use
different DOM contracts, and the mismatch throws before `resolve` runs. The
entrypoint has a `.catch` that will print the real error.

**A CSS class does nothing.** Tailwind v4 does not scan `.erb`. Classes used
only in a Rails view need `@source` in `app/frontend/styles/application.css`.

**A database trigger is not firing in tests.** Check `config.active_record.
schema_format` is still `:sql`. `schema.rb` cannot represent triggers, and with
the Ruby format the test database silently has none.

**Search returns nothing for a member you can see.** Their search documents may
be stale:

```bash
bin/rails runner 'Search::DocumentBuilder.rebuild_all(io: $stdout)'
```

**Jobs are not running.** `bin/jobs` has to be a separate process; it is not
started by `bin/dev`.

```bash
psql -d codebase_development_queue -c "SELECT kind, name FROM solid_queue_processes;"
```
