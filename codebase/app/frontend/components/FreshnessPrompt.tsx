import { router, usePage } from "@inertiajs/react";
import type { SharedProps } from "~/lib/types";

interface Prompt {
  kind: "freshness" | "graduation";
  headline: string;
  body: string;
  confirmLabel: string;
}

/**
 * P0-7. The whole retention loop, as one dismissible strip.
 *
 * Confirming is a single tap that opens no form (AC 2) — anything heavier and
 * people skip it, and G4 ends up measuring taps rather than truth. Dismissing
 * is honoured for 30 days regardless of how many times it happens (AC 1).
 */
export default function FreshnessPrompt() {
  const { freshnessPrompt } = usePage<SharedProps & { freshnessPrompt: Prompt | null }>().props;

  if (!freshnessPrompt) return null;

  const isGraduation = freshnessPrompt.kind === "graduation";

  return (
    <div
      className={`mb-6 rounded-lg border px-4 py-3 ${
        isGraduation ? "border-amber-200 bg-amber-50" : "border-slate-200 bg-slate-50"
      }`}
    >
      <p className={`text-sm font-medium ${isGraduation ? "text-amber-900" : "text-slate-900"}`}>
        {freshnessPrompt.headline}
      </p>
      <p className={`mt-1 text-sm ${isGraduation ? "text-amber-900" : "text-slate-600"}`}>
        {freshnessPrompt.body}
      </p>

      <div className="mt-3 flex flex-wrap items-center gap-2">
        {isGraduation ? (
          <>
            <button
              type="button"
              onClick={() => router.get("/profile/edit")}
              className="rounded-lg bg-slate-900 px-3 py-1.5 text-sm font-medium text-white transition hover:bg-slate-800"
            >
              {freshnessPrompt.confirmLabel}
            </button>
            <button
              type="button"
              onClick={() => router.post("/freshness/dismiss-graduation")}
              className="px-2 py-1.5 text-sm text-slate-600 hover:text-slate-900"
            >
              Not now
            </button>
          </>
        ) : (
          <>
            <button
              type="button"
              onClick={() => router.post("/freshness/confirm")}
              className="rounded-lg bg-slate-900 px-3 py-1.5 text-sm font-medium text-white transition hover:bg-slate-800"
            >
              {freshnessPrompt.confirmLabel}
            </button>
            <button
              type="button"
              onClick={() => router.get("/profile/edit")}
              className="rounded-lg border border-slate-300 px-3 py-1.5 text-sm transition hover:bg-white"
            >
              Update it
            </button>
            <button
              type="button"
              onClick={() => router.post("/freshness/dismiss")}
              className="px-2 py-1.5 text-sm text-slate-500 hover:text-slate-900"
            >
              Dismiss
            </button>
          </>
        )}
      </div>
    </div>
  );
}
