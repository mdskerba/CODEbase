import { Link } from "@inertiajs/react";
import type { InvestorPayload } from "~/lib/investor";

/**
 * The same two-column rail as PersonCard and ProjectCard. Where a person shows
 * a cohort and a project shows a semester range, an investor shows its score —
 * or, far more often, the fact that it does not have one yet.
 *
 * The rail says "3.8" or it says how many accounts are still needed. It never
 * says "—" where a number would go, because an empty slot next to a name reads
 * as a bad review to anyone scanning quickly.
 */
export default function InvestorCard({
  investor,
  minimum,
}: {
  investor: InvestorPayload;
  minimum: number;
}) {
  const overall = investor.aggregate?.overall;

  return (
    <article className="group grid grid-cols-[3.25rem_1fr] gap-4 border-b border-rule-soft py-4 transition-colors hover:bg-white">
      {/*
        The rail is one register, not four.

        It used to set the score at 16px/500 against a 15px/600 firm name, which
        made the number the largest thing in the row. That is precisely the
        authority the three-rating threshold exists to withhold — the code
        refused to compute an average from thin evidence, and the type scale
        handed it back. The name leads; the score annotates.
      */}
      <div className="flex flex-col items-start gap-1 pt-1">
        {!investor.rateable ? (
          // Not "unrated", which implies the accounts are merely missing.
          <span className="code-tag">person</span>
        ) : overall === undefined ? (
          <span className="code-tag">
            {investor.ratingCount === 0 ? "unrated" : `${investor.ratingCount}/${minimum}`}
          </span>
        ) : (
          <span className="code-tag tabular-nums text-ink">{overall.toFixed(1)}</span>
        )}
        {overall !== undefined && (
          <span className="code-tag">
            {investor.aggregate?.count} acct{investor.aggregate?.count === 1 ? "" : "s"}
          </span>
        )}
      </div>

      <div className="min-w-0">
        <div className="flex flex-wrap items-baseline gap-x-2 gap-y-1">
          <h3 className="text-[0.9375rem] font-semibold tracking-[-0.011em] text-ink">
            <Link
              href={`/investors/${investor.slug}`}
              className="decoration-rule underline-offset-[3px] hover:underline"
            >
              {investor.name}
            </Link>
          </h3>
          <span className="code-tag">{investor.kindLabel}</span>
          {!investor.rateable && (
            /*
              Shown plainly rather than hidden. An individual angel is in the
              database as a fact and is not rateable, and a member who came
              looking to leave an account should find out why here rather than
              from a form that refuses to submit.
            */
            <span className="code-tag text-warn">individual — not rated</span>
          )}
        </div>

        {investor.oneLiner && (
          <p className="mt-0.5 text-sm leading-snug text-ink-soft">{investor.oneLiner}</p>
        )}

        <p className="mt-1.5 flex flex-wrap gap-x-3 gap-y-1 text-xs text-muted">
          {investor.hq && (
            <span>{[investor.hq.city, investor.hq.country].filter(Boolean).join(", ")}</span>
          )}
          {investor.chequeRange && <span className="tabular-nums">{investor.chequeRange}</span>}
          {investor.stageLabels && <span>{investor.stageLabels.join(" · ")}</span>}
        </p>

        {investor.sectors && investor.sectors.length > 0 && (
          <ul className="mt-1.5 flex flex-wrap gap-x-2.5 gap-y-1">
            {investor.sectors.slice(0, 6).map((sector) => (
              <li key={sector.slug} className="code-tag">
                {sector.label}
              </li>
            ))}
          </ul>
        )}
      </div>
    </article>
  );
}
