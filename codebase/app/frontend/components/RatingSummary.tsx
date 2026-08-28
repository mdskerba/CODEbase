import type { InvestorAggregate } from "~/lib/investor";
import { SCORE_MAX } from "~/lib/investor";

/**
 * The aggregate, or an explicit statement that there is not one yet.
 *
 * There are no stars here. The palette carries one signal colour and sets typed
 * data in mono on purpose (see application.css), and a row of gold glyphs would
 * be the loudest thing in the application pointing at the one piece of data
 * least entitled to that confidence. A number and a bar say the same thing
 * without the borrowed authority.
 *
 * The withheld case is rendered rather than skipped. A conspicuous blank where
 * a score should be reads as a bug; "not enough accounts yet" is information,
 * and it is also an invitation to add the third one.
 */
export function ScoreBar({
  value,
  label,
  emphasis = false,
}: {
  value: number;
  label: string;
  emphasis?: boolean;
}) {
  const percentage = (value / SCORE_MAX) * 100;

  return (
    <div className="flex items-center gap-2.5">
      <span
        className={`tabular-nums ${
          emphasis
            ? "font-mono text-lg font-medium text-ink"
            : "code-tag w-6 text-right text-ink-soft"
        }`}
      >
        {value.toFixed(1)}
      </span>
      {/*
        The bar is decoration for a number that is already present as text, so
        it is hidden from assistive technology rather than duplicated into it.
      */}
      <div
        aria-hidden="true"
        className="h-1 w-16 overflow-hidden rounded-full bg-rule-soft"
      >
        <div className="h-full rounded-full bg-signal" style={{ width: `${percentage}%` }} />
      </div>
      <span className="text-xs text-ink-soft">{label}</span>
    </div>
  );
}

export default function RatingSummary({
  aggregate,
  ratingCount,
  minimum,
}: {
  aggregate?: InvestorAggregate;
  ratingCount: number;
  minimum: number;
}) {
  if (!aggregate) {
    return (
      <div className="rounded-lg border border-dashed border-rule px-4 py-3">
        <p className="text-sm text-ink-soft">
          {ratingCount === 0
            ? "No first-hand accounts yet."
            : `${ratingCount} first-hand ${ratingCount === 1 ? "account" : "accounts"}, below the ${minimum} needed for an average.`}
        </p>
        <p className="mt-1 text-xs text-muted">
          {ratingCount === 0
            ? "If you have pitched them, raised from them, or been passed on, the next founder would want to know."
            : "Read them below and weigh them yourself — one or two accounts of one firm are experiences, not a score."}
        </p>
      </div>
    );
  }

  return (
    <div className="rounded-lg border border-rule bg-white px-4 py-3.5">
      <div className="flex items-baseline justify-between gap-3">
        <span className="label-eyebrow">Overall</span>
        <span className="code-tag">
          {aggregate.count} account{aggregate.count === 1 ? "" : "s"}
        </span>
      </div>

      {aggregate.overall !== undefined && (
        <div className="mt-2">
          <ScoreBar value={aggregate.overall} label={`out of ${SCORE_MAX}`} emphasis />
        </div>
      )}

      {aggregate.axes && aggregate.axes.length > 0 && (
        <ul className="mt-3 grid gap-1.5 border-t border-rule-soft pt-3">
          {aggregate.axes.map((axis) => (
            <li key={axis.axis}>
              <ScoreBar value={axis.value} label={axis.label} />
            </li>
          ))}
        </ul>
      )}

      {aggregate.wouldWorkWithAgain && (
        <p className="mt-3 border-t border-rule-soft pt-3 text-sm text-ink-soft">
          <span className="font-mono tabular-nums text-ink">
            {aggregate.wouldWorkWithAgain.yes} of {aggregate.wouldWorkWithAgain.of}
          </span>{" "}
          would work with them again.
        </p>
      )}
    </div>
  );
}
