import { Head, Link, router } from "@inertiajs/react";
import { useState } from "react";
import RatingForm from "~/components/RatingForm";
import RatingSummary from "~/components/RatingSummary";
import SuggestionStatus from "~/components/SuggestionStatus";
import type { InvestorPayload, RatingOptions, RatingPayload } from "~/lib/investor";

interface Props {
  investor: InvestorPayload;
  aggregateWithheld: boolean;
  minimumForAggregate: number;
  ratings: RatingPayload[];
  ownRating: RatingPayload | null;
  canRate: boolean;
  hasRatingConsent: boolean;
  ratingOptions: RatingOptions;
}

export default function Show({
  investor,
  minimumForAggregate,
  ratings,
  ownRating,
  canRate,
  hasRatingConsent,
  ratingOptions,
}: Props) {
  const [composing, setComposing] = useState(false);
  const [editing, setEditing] = useState(false);

  const others = ratings.filter((rating) => !rating.isOwn);

  return (
    <>
      <Head title={`${investor.name} — CODEbase`} />
      <main className="mx-auto max-w-3xl px-6 pt-8 pb-12">
        <Link href="/investors" className="code-tag hover:text-ink">
          ← All investors
        </Link>

        <header className="mt-3 border-b border-rule pb-5">
          <div className="flex flex-wrap items-baseline gap-x-3 gap-y-1">
            <h1 className="display-md text-ink">{investor.name}</h1>
            <span className="code-tag">{investor.kindLabel}</span>
            {investor.curated && <span className="code-tag text-signal">curated</span>}
          </div>

          {investor.oneLiner && (
            <p className="mt-1.5 text-sm text-ink-soft">{investor.oneLiner}</p>
          )}

          <dl className="mt-3 flex flex-wrap gap-x-6 gap-y-1.5 text-sm">
            {investor.hq && (
              <Fact label="Based">
                {[investor.hq.city, investor.hq.country].filter(Boolean).join(", ")}
              </Fact>
            )}
            {investor.stageLabels && <Fact label="Stage">{investor.stageLabels.join(", ")}</Fact>}
            {investor.chequeRange && <Fact label="Cheque">{investor.chequeRange}</Fact>}
            {investor.website && (
              <Fact label="Web">
                <a
                  href={investor.website}
                  rel="noopener noreferrer nofollow external"
                  target="_blank"
                  className="text-signal underline decoration-signal-rule underline-offset-2"
                >
                  {investor.website.replace(/^https?:\/\//, "")}
                </a>
              </Fact>
            )}
          </dl>

          {investor.sectors && investor.sectors.length > 0 && (
            <ul className="mt-2.5 flex flex-wrap gap-x-2.5 gap-y-1">
              {investor.sectors.map((sector) => (
                <li key={sector.slug} className="code-tag">
                  {sector.label}
                </li>
              ))}
            </ul>
          )}

          {investor.description && (
            <p className="mt-3 max-w-prose text-sm leading-relaxed text-ink-soft">
              {investor.description}
            </p>
          )}
        </header>

        {/* What happened to it, for the member who suggested it. */}
        {investor.review && (
          <div className="mt-6">
            <SuggestionStatus investor={investor} />
          </div>
        )}

        {/*
          A suggestion still waiting on a moderator cannot be rated — nobody
          else can see it yet, so an account of it would be shouting into an
          empty room. Say that rather than showing a compose form that the
          server would refuse.
        */}
        {investor.state !== "published" ? null : (
        <>
        {/*
          Only for a firm. On a non-rateable entry the empty state would read
          "if you have pitched them, the next founder would want to know" —
          inviting an account the system will then refuse, about the one kind of
          subject it exists to protect.
        */}
        {canRate && (
          <section className="mt-6">
            <RatingSummary
              aggregate={investor.aggregate}
              ratingCount={investor.ratingCount}
              minimum={minimumForAggregate}
            />
          </section>
        )}

        {/*
          An individual angel is in the database as a fact and is not rateable.
          Saying why, here, is better than a form that refuses on submit — and
          the reason is worth a member knowing.
        */}
        {!canRate && (
          <p className="mt-4 rounded-lg border border-warn bg-warn-bg px-4 py-3 text-sm text-warn">
            This is an individual rather than a firm, so there are no ratings.
            Published accounts of a named person would be a public statement
            about someone who has no account here and no way to answer it.
          </p>
        )}

        {canRate && (
          <section className="mt-6">
            {/*
              Without this, a member who has turned the purpose off sees their
              rating on the page, clicks "Restore it", and nothing observable
              happens — the rating is published and still invisible to everyone
              else. Saying so, with the route to fix it, is the difference
              between a setting and a haunting.
            */}
            {!hasRatingConsent && ownRating && (
              <p className="mb-4 rounded-lg border border-warn bg-warn-bg px-4 py-3 text-sm text-warn">
                Your ratings are hidden from other members because you have
                turned off “publish my investor ratings” in{" "}
                <Link href="/settings/privacy" className="underline underline-offset-2">
                  Privacy settings
                </Link>
                . Turning it back on makes them visible again.
              </p>
            )}

            {ownRating && !editing ? (
              <div className="rounded-lg border border-signal-rule bg-signal-bg px-4 py-3">
                <p className="text-sm text-signal">
                  You added your account of {investor.name}
                  {ownRating.state === "withdrawn" && " — it is currently withdrawn and hidden"}.
                </p>
                <div className="mt-2 flex flex-wrap gap-3">
                  {ownRating.canEdit && (
                    <button
                      type="button"
                      onClick={() => setEditing(true)}
                      className="text-sm font-medium text-signal underline underline-offset-2"
                    >
                      Edit it
                    </button>
                  )}
                  {ownRating.state === "published" ? (
                    <button
                      type="button"
                      onClick={() =>
                        router.delete(`/investors/${investor.slug}/ratings/${ownRating.id}`, {
                          preserveScroll: true,
                        })
                      }
                      className="text-sm text-muted underline underline-offset-2 hover:text-ink"
                    >
                      Withdraw it
                    </button>
                  ) : (
                    <button
                      type="button"
                      onClick={() =>
                        router.patch(
                          `/investors/${investor.slug}/ratings/${ownRating.id}`,
                          { investor_rating: { state: "published" } },
                          { preserveScroll: true },
                        )
                      }
                      className="text-sm text-muted underline underline-offset-2 hover:text-ink"
                    >
                      Restore it
                    </button>
                  )}
                </div>
              </div>
            ) : composing || editing ? (
              <RatingForm
                investorSlug={investor.slug}
                investorName={investor.name}
                options={ratingOptions}
                existing={editing ? (ownRating ?? undefined) : undefined}
                needsConsent={!hasRatingConsent}
                onCancel={() => {
                  setComposing(false);
                  setEditing(false);
                }}
              />
            ) : (
              <button
                type="button"
                onClick={() => setComposing(true)}
                className="rounded-lg bg-ink px-4 py-2 text-sm font-medium text-paper transition hover:bg-ink-soft"
              >
                Add your experience
              </button>
            )}
          </section>
        )}

        {ownRating && !editing && (
          <section className="mt-8">
            <h2 className="label-eyebrow">Your account</h2>
            <RatingEntry rating={ownRating} />
          </section>
        )}

        {others.length > 0 && (
          <section className="mt-8">
            <h2 className="label-eyebrow">
              {others.length} first-hand {others.length === 1 ? "account" : "accounts"}
            </h2>
            <ul className="mt-1">
              {others.map((rating) => (
                <li key={rating.id}>
                  <RatingEntry rating={rating} />
                </li>
              ))}
            </ul>
          </section>
        )}
        </>
        )}
      </main>
    </>
  );
}

function Fact({ label, children }: { label: string; children: React.ReactNode }) {
  return (
    <div>
      <dt className="code-tag">{label}</dt>
      <dd className="text-ink-soft">{children}</dd>
    </div>
  );
}

function RatingEntry({ rating }: { rating: RatingPayload }) {
  return (
    <article className="border-b border-rule-soft py-4">
      <div className="flex flex-wrap items-baseline justify-between gap-x-3 gap-y-1">
        <div className="flex flex-wrap items-baseline gap-x-2">
          {/* Attributed. That is the deal, and it is what keeps these civil. */}
          {rating.author.id ? (
            <Link
              href={`/people/${rating.author.id}`}
              className="text-sm font-medium text-ink decoration-rule underline-offset-[3px] hover:underline"
            >
              {rating.author.name}
            </Link>
          ) : (
            <span className="text-sm font-medium text-muted">{rating.author.name}</span>
          )}
          {rating.author.cohort && <span className="code-tag">{rating.author.cohort}</span>}
        </div>

        <span className="font-mono text-sm tabular-nums text-ink">{rating.overall}/5</span>
      </div>

      <p className="mt-1 flex flex-wrap gap-x-2.5 text-xs text-muted">
        <span>{rating.interactionLabel}</span>
        {rating.interactionPeriod && <span>· {rating.interactionPeriod}</span>}
        {rating.project && (
          <Link href={`/projects/${rating.project.id}`} className="hover:text-ink">
            · {rating.project.title}
          </Link>
        )}
        {rating.state !== "published" && (
          <span className="text-warn">· {rating.state.replace(/_/g, " ")}</span>
        )}
      </p>

      {rating.body && (
        <p className="mt-2 max-w-prose text-sm leading-relaxed text-ink-soft">{rating.body}</p>
      )}

      {rating.scores.length > 1 && (
        <ul className="mt-2 flex flex-wrap gap-x-4 gap-y-1">
          {rating.scores
            .filter((score) => score.axis !== "overall")
            .map((score) => (
              <li key={score.axis} className="code-tag">
                {score.label} <span className="text-ink-soft">{score.value}</span>
              </li>
            ))}
        </ul>
      )}

      {rating.moderationNote && (
        <p className="mt-2 rounded-md border border-warn bg-warn-bg px-3 py-2 text-xs text-warn">
          Hidden by a moderator: {rating.moderationNote}
        </p>
      )}

      {!rating.isOwn && rating.state === "published" && (
        <button
          type="button"
          onClick={() => {
            const reason = window.prompt(
              "What is wrong with this account? This goes to the directory administrator.",
            );
            if (!reason) return;

            router.post(
              "/reports",
              { type: "InvestorRating", id: rating.id, reason: "inaccurate", details: reason },
              { preserveScroll: true },
            );
          }}
          className="code-tag mt-2 hover:text-ink"
        >
          Report this
        </button>
      )}
    </article>
  );
}
