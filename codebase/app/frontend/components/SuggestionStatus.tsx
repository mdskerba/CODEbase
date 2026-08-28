import { Link } from "@inertiajs/react";
import type { InvestorPayload } from "~/lib/investor";

/**
 * What happened to a suggestion the viewer made.
 *
 * Suggestions used to vanish on submit: the entry landed in `proposed`, the
 * presenter returned nil to everyone but a moderator, and the member got a
 * flash message and no way to tell whether it had been published, refused, or
 * forgotten. This is the answer, and it is only ever shown to the person who
 * asked the question.
 *
 * `merged` reads as a success on purpose. The firm IS in the database — the
 * member was right that it belonged there, they just did not know it was
 * already listed under another name.
 */
const TONE: Record<string, string> = {
  pending: "border-rule bg-paper text-ink-soft",
  published: "border-signal-rule bg-signal-bg text-signal",
  merged: "border-signal-rule bg-signal-bg text-signal",
  declined: "border-warn bg-warn-bg text-warn",
};

export default function SuggestionStatus({
  investor,
  compact = false,
}: {
  investor: InvestorPayload;
  compact?: boolean;
}) {
  const review = investor.review;
  if (!review) return null;

  const headline = {
    pending: "Waiting for a moderator to review it.",
    published: "Added to the database — thank you.",
    merged: `Already listed as ${review.mergedInto}.`,
    declined: "Not added.",
  }[review.outcome];

  return (
    <div className={`rounded-lg border px-4 py-3 ${TONE[review.outcome]}`}>
      <p className="text-sm">
        {compact && (
          <>
            {review.outcome === "published" || review.outcome === "merged" ? (
              <Link href={`/investors/${investor.slug}`} className="font-medium underline underline-offset-2">
                {investor.name}
              </Link>
            ) : (
              <span className="font-medium">{investor.name}</span>
            )}
            {" — "}
          </>
        )}
        {headline}
      </p>

      {/* The reason a suggestion was refused. Shown because the person who made
          it is the only one positioned to correct it. */}
      {review.note && <p className="mt-1 text-xs">{review.note}</p>}

      {review.outcome === "merged" && (
        <p className="mt-1 text-xs">
          Your suggestion was right — it was already here under a different name.
        </p>
      )}
    </div>
  );
}
