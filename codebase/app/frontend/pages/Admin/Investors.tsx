import { Head, Link, router } from "@inertiajs/react";

interface AdminInvestor {
  id: string;
  slug: string;
  name: string;
  kind: string;
  kindLabel: string;
  rateable: boolean;
  oneLiner?: string;
  website?: string;
  curated: boolean;
  state: string;
  proposedBy?: string;
  ratingCount: number;
}

interface AdminRating {
  id: string;
  investor: string;
  investorSlug: string;
  author?: string;
  interactionLabel: string;
  interactionPeriod?: string;
  overall: number;
  body?: string;
  state: string;
  moderationNote?: string;
}

interface AdminList {
  id: string;
  title: string;
  slug: string;
  description?: string;
  state: string;
  entries: { investorId: string; name: string; note?: string }[];
}

interface Props {
  proposed: AdminInvestor[];
  published: AdminInvestor[];
  hiddenRatings: AdminRating[];
  reportedRatings: AdminRating[];
  lists: AdminList[];
}

/**
 * The moderation surface for a set of records whose subjects cannot see them.
 *
 * A firm has no account here, cannot read what is written about it, and will
 * usually hear about an entry second-hand if at all. Every button on this page
 * writes an immutable audit entry for that reason: the accountability has to
 * sit somewhere, and it cannot sit with the subject.
 */
export default function Investors({
  proposed,
  published,
  hiddenRatings,
  reportedRatings,
  lists,
}: Props) {
  return (
    <>
      <Head title="Investors — Admin — CODEbase" />
      <main className="mx-auto max-w-3xl px-6 pt-8 pb-12">
        <h1 className="display-md text-ink">Investor database</h1>
        <p className="mt-1 text-sm text-ink-soft">
          Every action here is logged with your name and reason, permanently.
        </p>

        <Section
          title="Reported accounts"
          count={reportedRatings.length}
          empty="Nothing reported."
          tone="danger"
        >
          {reportedRatings.map((rating) => (
            <RatingRow key={rating.id} rating={rating} action="hide" />
          ))}
        </Section>

        <Section
          title="Suggested investors"
          count={proposed.length}
          empty="No suggestions waiting."
        >
          {proposed.map((investor) => (
            <article key={investor.id} className="border-b border-rule-soft py-3">
              <div className="flex flex-wrap items-baseline justify-between gap-2">
                <div>
                  <span className="text-sm font-medium text-ink">{investor.name}</span>{" "}
                  <span className="code-tag">{investor.kindLabel}</span>
                  {!investor.rateable && (
                    <span className="code-tag text-warn"> · not rateable</span>
                  )}
                </div>
                <span className="code-tag">
                  {investor.proposedBy ? `suggested by ${investor.proposedBy}` : "no proposer"}
                </span>
              </div>

              {investor.oneLiner && (
                <p className="mt-0.5 text-sm text-ink-soft">{investor.oneLiner}</p>
              )}
              {investor.website && <p className="code-tag mt-0.5">{investor.website}</p>}

              <div className="mt-2 flex gap-3">
                <button
                  type="button"
                  onClick={() => router.post(`/admin/investors/${investor.id}/publish`)}
                  className="rounded-md bg-ink px-3 py-1 text-xs font-medium text-paper hover:bg-ink-soft"
                >
                  Publish
                </button>
                {/*
                  A suggestion the member can now watch needs a possible ending.
                  The reason is required and they are shown it.
                */}
                <button
                  type="button"
                  onClick={() => {
                    const reason = window.prompt(
                      "Why is this not being added? Whoever suggested it will see this.",
                    );
                    if (!reason) return;

                    router.post(`/admin/investors/${investor.id}/decline`, { reason });
                  }}
                  className="rounded-md border border-rule px-3 py-1 text-xs font-medium text-ink hover:border-danger hover:text-danger"
                >
                  Decline
                </button>
                <button
                  type="button"
                  onClick={() => {
                    const into = window.prompt(
                      "Merge into which investor? Paste the slug of the surviving entry.",
                    );
                    if (!into) return;

                    const target = published.find((i) => i.slug === into.trim());
                    if (!target) {
                      window.alert("No published investor with that slug.");
                      return;
                    }

                    router.post(`/admin/investors/${investor.id}/merge`, {
                      into_id: target.id,
                      reason: "duplicate of an existing entry",
                    });
                  }}
                  className="text-xs text-muted underline underline-offset-2 hover:text-ink"
                >
                  Merge into an existing entry
                </button>
              </div>
            </article>
          ))}
        </Section>

        <Section
          title="Hidden accounts"
          count={hiddenRatings.length}
          empty="Nothing hidden."
        >
          {hiddenRatings.map((rating) => (
            <RatingRow key={rating.id} rating={rating} action="unhide" />
          ))}
        </Section>

        {/*
          A list is the answer to "where would I start", which a facet rail
          cannot give you unless you already know what to filter for.
        */}
        <section className="mt-8">
          <h2 className="label-eyebrow">
            Curated lists <span className="tabular-nums">({lists.length})</span>
          </h2>

          {lists.length === 0 && (
            <p className="mt-1 text-sm text-muted">
              None yet. A list groups published investors under a heading members
              can browse from the index.
            </p>
          )}

          {lists.map((list) => (
            <article key={list.id} className="border-b border-rule-soft py-3">
              <div className="flex flex-wrap items-baseline justify-between gap-2">
                <div>
                  <span className="text-sm font-medium text-ink">{list.title}</span>{" "}
                  <span className={`code-tag ${list.state === "draft" ? "text-warn" : ""}`}>
                    {list.state} · {list.entries.length}
                  </span>
                </div>
                <div className="flex gap-3">
                  <button
                    type="button"
                    onClick={() => {
                      const slug = window.prompt("Add which investor? Paste its slug.");
                      if (!slug) return;
                      const note = window.prompt("Why is it on this list? (optional)") ?? "";
                      router.post(`/admin/investor_lists/${list.id}/add_investor`, {
                        investor_id: slug.trim(),
                        note,
                      });
                    }}
                    className="text-xs text-muted underline underline-offset-2 hover:text-ink"
                  >
                    Add an investor
                  </button>
                  <button
                    type="button"
                    onClick={() =>
                      router.patch(`/admin/investor_lists/${list.id}`, {
                        investor_list: { state: list.state === "published" ? "draft" : "published" },
                      })
                    }
                    className="text-xs text-muted underline underline-offset-2 hover:text-ink"
                  >
                    {list.state === "published" ? "Unpublish" : "Publish"}
                  </button>
                  <button
                    type="button"
                    onClick={() => {
                      if (!window.confirm(`Delete "${list.title}"? No investor or rating is touched.`)) return;
                      router.delete(`/admin/investor_lists/${list.id}`);
                    }}
                    className="text-xs text-muted underline underline-offset-2 hover:text-danger"
                  >
                    Delete
                  </button>
                </div>
              </div>

              {list.description && (
                <p className="mt-0.5 text-sm text-ink-soft">{list.description}</p>
              )}

              {list.entries.length > 0 && (
                <ul className="mt-1.5 grid gap-1">
                  {list.entries.map((entry) => (
                    <li key={entry.investorId} className="flex items-baseline justify-between gap-3">
                      <span className="text-sm text-ink-soft">
                        {entry.name}
                        {entry.note && <span className="code-tag"> — {entry.note}</span>}
                      </span>
                      <button
                        type="button"
                        onClick={() =>
                          router.delete(
                            `/admin/investor_lists/${list.id}/remove_investor?investor_id=${entry.investorId}`,
                          )
                        }
                        className="code-tag hover:text-danger"
                      >
                        remove
                      </button>
                    </li>
                  ))}
                </ul>
              )}
            </article>
          ))}

          <button
            type="button"
            onClick={() => {
              const title = window.prompt('Name the list, e.g. "Berlin, pre-seed"');
              if (!title) return;
              const description = window.prompt("One line about it (optional)") ?? "";
              router.post("/admin/investor_lists", {
                investor_list: { title, description },
              });
            }}
            className="mt-3 rounded-md border border-rule px-3 py-1 text-xs font-medium text-ink hover:border-ink"
          >
            New list
          </button>
        </section>

        <Section
          title="Published investors"
          count={published.length}
          empty="The database is empty."
        >
          <ul className="grid gap-1 py-2">
            {published.map((investor) => (
              <li key={investor.id} className="flex items-baseline justify-between gap-3">
                <Link
                  href={`/investors/${investor.slug}`}
                  className="text-sm text-ink decoration-rule underline-offset-[3px] hover:underline"
                >
                  {investor.name}
                </Link>
                <span className="code-tag tabular-nums">
                  {investor.curated ? "curated · " : ""}
                  {investor.ratingCount} acct{investor.ratingCount === 1 ? "" : "s"}
                </span>
              </li>
            ))}
          </ul>
        </Section>
      </main>
    </>
  );
}

function Section({
  title,
  count,
  empty,
  tone,
  children,
}: {
  title: string;
  count: number;
  empty: string;
  tone?: "danger";
  children: React.ReactNode;
}) {
  return (
    <section className="mt-8">
      <h2 className={`label-eyebrow ${tone === "danger" && count > 0 ? "text-danger" : ""}`}>
        {title} <span className="tabular-nums">({count})</span>
      </h2>
      {count === 0 ? <p className="mt-1 text-sm text-muted">{empty}</p> : children}
    </section>
  );
}

function RatingRow({ rating, action }: { rating: AdminRating; action: "hide" | "unhide" }) {
  return (
    <article className="border-b border-rule-soft py-3">
      <div className="flex flex-wrap items-baseline justify-between gap-2">
        <div>
          <Link
            href={`/investors/${rating.investorSlug}`}
            className="text-sm font-medium text-ink hover:underline"
          >
            {rating.investor}
          </Link>{" "}
          <span className="code-tag">
            {rating.author ?? "former member"} · {rating.interactionLabel}
            {rating.interactionPeriod ? ` · ${rating.interactionPeriod}` : ""}
          </span>
        </div>
        <span className="font-mono text-sm tabular-nums text-ink">{rating.overall}/5</span>
      </div>

      {rating.body && (
        <p className="mt-1 max-w-prose text-sm leading-relaxed text-ink-soft">{rating.body}</p>
      )}

      {rating.moderationNote && (
        <p className="code-tag mt-1 text-warn">Hidden: {rating.moderationNote}</p>
      )}

      <div className="mt-2">
        {action === "hide" ? (
          <button
            type="button"
            onClick={() => {
              /*
                A reason is required by the controller, not merely encouraged.
                The author is shown this text — they are the only person
                positioned to correct the entry, and a takedown they cannot see
                the ground for is indistinguishable from a bug.
              */
              const reason = window.prompt("Why is this being hidden? The author will see this.");
              if (!reason) return;

              router.post(`/admin/investor_ratings/${rating.id}/hide`, { reason });
            }}
            className="rounded-md border border-danger px-3 py-1 text-xs font-medium text-danger hover:bg-danger-bg"
          >
            Hide this account
          </button>
        ) : (
          <button
            type="button"
            onClick={() =>
              router.post(`/admin/investor_ratings/${rating.id}/unhide`, {
                reason: "restored after review",
              })
            }
            className="rounded-md border border-rule px-3 py-1 text-xs font-medium text-ink hover:border-ink"
          >
            Restore it
          </button>
        )}
      </div>
    </article>
  );
}
