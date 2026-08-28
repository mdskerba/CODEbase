# Data protection documentation

> **These are drafts prepared for review by the university's Data Protection
> Officer. They are not legal advice, and they have not been reviewed by a
> lawyer.** The PRD is explicit on this point (P0-9): "I am not a lawyer and
> this is not legal advice — the DPO must review before launch (G5)."
>
> **Launch is blocked on that review.** Nothing here should be treated as a
> finished compliance position.

## What is in here

| File | What it is |
|---|---|
| `art30-record.md` | Record of processing activities (Art. 30) |
| `dpia-screening.md` | The DPIA screening decision, documented rather than skipped |
| `processors.md` | Every third party that touches personal data, with EU-residency evidence |
| `privacy-notice.en.md` | Privacy notice, English |
| `privacy-notice.de.md` | Privacy notice, German |
| `backup-and-erasure.md` | How Art. 17 erasure propagates to backups within 30 days |

## The two questions these documents cannot answer

Both belong to the university, and both are flagged in the PRD as blocking:

- **OQ-2 — who is the data controller?** The university, or a student
  initiative? This determines who signs the processor agreements, who answers
  Art. 15 requests, and who carries liability. Every document here has
  `[CONTROLLER]` where that answer goes. The PRD's own assessment: "A
  student-run tool holding student data with informal university blessing is
  the worst of both worlds."

- **OQ-4 — who operates and moderates this in year two?** P0-10 requires a
  named human, and `MODERATION_EMAIL` needs a real address behind it.

## Design decisions a reviewer should look at first

1. **Legal basis is consent (Art. 6(1)(a)), granular and per purpose.** Not
   legitimate interest. Participation is voluntary and enrolment does not imply
   membership — no `people` row exists until someone has actively agreed.

2. **Erasure anonymises shared records rather than cascading.** Deleting a
   person converts their project memberships to "Former member" and leaves the
   project intact. This is the non-obvious interpretation the PRD asks to be
   documented: a project is joint work, and one member's right to erasure does
   not extend to deleting other people's record of what they built.

3. **Hidden fields are genuinely unsearchable, not merely unrendered.** Search
   documents are partitioned by visibility, so a field set to "hidden" is
   absent from the index a viewer queries. Hiding a field at render time while
   leaving it searchable would still disclose it — the result set is itself the
   disclosure.

4. **No third-party analytics.** Metrics come from a first-party events table
   in the same database. Every analytics product would be another processor for
   a handful of counters.

5. **The contact relay never discloses an address.** Members message each other
   through a one-way relay; the recipient replies by ordinary email if they
   choose, disclosing their address on their own terms.
