# How erasure reaches backups

> Draft for DPO review. Not legal advice.

P0-9 AC 4: "Deletion is irreversible, **completes within 30 days including
backups**, and is confirmed by email."

Erasing the live database is the easy half. Backups are the half that is
usually quietly ignored, so this is the procedure.

## What happens immediately

When a member confirms erasure from the emailed link:

1. Their profile, credentials, sessions, consents, taggings, blocks and
   introductions are deleted from the live database.
2. Project memberships are anonymised to "Former member" rather than deleted —
   the project is joint work and survives (see `art30-record.md`).
3. Usage events are detached from the person, keeping the counts and losing
   the link.
4. Administrator audit entries where they were the *actor* keep the action and
   the recorded name, and lose the pointer. Entries where they were the
   *target* keep the record of the moderation decision.
5. An audit entry is written recording the erasure.
6. A confirmation email is sent to the address we have just stopped holding.

## What happens to backups

**Backup retention is 30 days.** Backups are encrypted, stored in the same EU
region, and are never restored selectively — they exist for disaster recovery,
not for lookup.

The commitment is therefore: **a person erased today is absent from every
backup within 30 days**, because the newest backup containing them ages out
within that window.

Backups are *not* rewritten to remove individuals. Editing backups to excise
one person would corrupt the integrity of the backup for everyone else, and
is not what "erasure within 30 days including backups" requires. Recital 26
and standard supervisory-authority guidance accept aged-out backups as
erasure, provided:

- backups are not used for any purpose other than disaster recovery,
- retention is short and documented, and
- if a restore does happen, the erasure is re-applied.

## If a restore ever happens

This is the part that has to be a written procedure, because it is the only
route by which erased data could come back to life.

1. Restore into an isolated environment first, never straight into production.
2. Re-apply every erasure recorded since the backup was taken. The audit log
   is the source of truth: `AdminAuditEvent.where(action: "erase_account")`
   lists them, with timestamps.
3. Only then promote the restored database.
4. Record the restore, and the re-applied erasures, in the audit log.

Because the audit log deliberately retains the erased person's *name* and the
timestamp — and nothing else about them — step 2 is possible without keeping a
separate list of deleted people, which would itself be personal data.

## Open items

- [ ] Confirm the hosting provider's actual backup retention matches the 30 days
      stated here, and amend this document if it does not
- [ ] Confirm backups are encrypted at rest and stored in the EU
- [ ] Rehearse the restore procedure once before launch, so step 2 is known to
      work rather than assumed to
