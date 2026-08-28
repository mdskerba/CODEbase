import { useForm } from "@inertiajs/react";
import { useId, useRef, useState } from "react";
import type { RatingOptions, RatingPayload } from "~/lib/investor";
import { SCORE_MAX } from "~/lib/investor";

/**
 * Writing one's own account of one dealing with a firm.
 *
 * Two things in here are load-bearing rather than decorative:
 *
 * 1. The interaction fields come FIRST and submit is disabled without them.
 *    A rating with nothing behind it is an opinion about a stranger, and the
 *    order of the form is what tells a member that this is a first-hand account
 *    they are being asked for rather than a verdict.
 *
 * 2. The note above the free-text box. Ratings are about firms, and a firm is
 *    outside the GDPR — but a sentence naming the partner who ghosted you is
 *    personal data about that partner regardless of what the schema holds.
 *    No column type prevents this. Asking plainly, at the moment of writing, is
 *    the mitigation that actually works.
 */
/**
 * The axes a member may leave unanswered. Mirrors
 * InvestorRating::OPTIONAL_AXES — `overall` is not here because submit is
 * already gated on it being set.
 */
const OPTIONAL_AXES = [
  "responsiveness",
  "process_clarity",
  "terms_fairness",
  "helpfulness_after",
] as const;

export default function RatingForm({
  investorSlug,
  investorName,
  options,
  existing,
  needsConsent,
  onCancel,
}: {
  investorSlug: string;
  investorName: string;
  options: RatingOptions;
  existing?: RatingPayload;
  needsConsent: boolean;
  onCancel?: () => void;
}) {
  const [attempted, setAttempted] = useState(false);
  const kindRef = useRef<HTMLSelectElement>(null);
  const whenRef = useRef<HTMLInputElement>(null);
  const overallRef = useRef<HTMLInputElement>(null);
  const consentRef = useRef<HTMLInputElement>(null);
  const summaryId = useId();

  const form = useForm({
    consent: needsConsent ? false : undefined,
    investor_rating: {
      interaction_kind: existing?.interactionKind ?? "",
      // Prefilled when editing. Stored as a full date, carried as a month, and
      // sent back as the first of that month — the day is never shown and never
      // asked for, so round-tripping it would only invent precision.
      interaction_at: existing?.interactionMonth ? `${existing.interactionMonth}-01` : "",
      project_id: existing?.project?.id ?? "",
      overall: existing?.overall ?? 0,
      responsiveness: scoreFor(existing, "responsiveness"),
      process_clarity: scoreFor(existing, "process_clarity"),
      terms_fairness: scoreFor(existing, "terms_fairness"),
      helpfulness_after: scoreFor(existing, "helpfulness_after"),
      would_work_with_again: existing?.wouldWorkWithAgain ?? null,
      body: existing?.body ?? "",
      state: "published",
    },
  });

  const values = form.data.investor_rating;

  /*
    Submit stays ENABLED even when the form is incomplete.

    It used to be `disabled`, with the reason in a sibling paragraph tied to
    nothing. A disabled button is not focusable, so a keyboard or screen-reader
    user could neither reach the control nor discover why it would not work —
    the primary task simply dead-ended. Validating on submit and moving focus to
    the first thing that is missing tells everyone the same story, in the same
    order, by the same means.
  */
  const missing: { field: string; label: string; focus: () => void }[] = [];
  if (values.interaction_kind === "") {
    missing.push({ field: "interaction_kind", label: "what happened", focus: () => kindRef.current?.focus() });
  }
  if (values.interaction_at === "") {
    missing.push({ field: "interaction_at", label: "when it happened", focus: () => whenRef.current?.focus() });
  }
  if (values.overall < 1) {
    missing.push({ field: "overall", label: "an overall score", focus: () => overallRef.current?.focus() });
  }
  if (needsConsent && form.data.consent !== true) {
    missing.push({ field: "consent", label: "your agreement to publish it", focus: () => consentRef.current?.focus() });
  }

  function set<K extends keyof typeof values>(key: K, value: (typeof values)[K]) {
    form.setData("investor_rating", { ...values, [key]: value });
  }

  function submit(event: React.FormEvent) {
    event.preventDefault();

    if (missing.length > 0) {
      setAttempted(true);
      missing[0]?.focus();
      return;
    }

    setAttempted(false);

    /*
      ScoreInput uses 0 for "not answered" because a radio group needs some
      value to mean nothing-selected. The server does not: an unanswered axis is
      NULL, and 0 fails the 1-5 check constraint. Translating here rather than
      loosening the constraint keeps "a score is between 1 and 5" true in the
      database, which is where it does the work.
    */
    // transform, not setData: setData is a React state update and would not
    // have landed by the time the request is built, so the first submit would
    // send the untranslated zeroes and the second would send the right thing.
    form.transform((payload) => {
      const rating = { ...(payload.investor_rating as Record<string, unknown>) };

      for (const axis of OPTIONAL_AXES) {
        if (rating[axis] === 0) rating[axis] = "";
      }

      return { ...payload, investor_rating: rating };
    });

    const options = { preserveScroll: true };

    if (existing) {
      form.patch(`/investors/${investorSlug}/ratings/${existing.id}`, options);
    } else {
      form.post(`/investors/${investorSlug}/ratings`, options);
    }
  }

  return (
    /*
      noValidate is load-bearing, and this was found the hard way.

      With `required` on the select and the month input, the browser's own
      constraint validation intercepts the click and never fires `submit` — so
      the validation below, the error summary and the focus move were all dead
      code in a real browser, not just under test. Native validation also cannot
      express the two conditions that matter most here: an overall score, which
      lives in a radio group, and consent, which is a checkbox outside the
      fieldset.

      The `required` attributes stay: they still convey required-ness to
      assistive technology. This only suppresses the browser's competing UI so
      one mechanism reports all four conditions in one place.
    */
    <form onSubmit={submit} noValidate className="rounded-lg border border-rule bg-white p-5">
      {/*
        h2, not h3: the outline used to run H1 -> H3 -> H2, which skips a level
        and arrives out of order. And one step down from display-md, because at
        display-md this panel heading was byte-identical to the page title it
        sits beneath.
      */}
      <h2 className="text-lg font-semibold tracking-[-0.015em] text-ink">
        {existing ? "Edit your account" : `Your experience with ${investorName}`}
      </h2>

      <fieldset className="mt-4">
        {/* The legend names the group; the field below it names the field.
            Both saying "What happened" read as a stutter. */}
        <legend className="label-eyebrow">The interaction</legend>

        <div className="mt-2 grid gap-3 sm:grid-cols-2">
          <label className="block">
            {/*
              Visible, not sr-only. The select carries its own placeholder, but
              the date field beside it rendered as "--------- ----" with no name
              at all — the weakest moment in the whole form. Labelling one and
              not the other is what made it look broken rather than empty.
            */}
            <span className="code-tag">What happened</span>
            <select
              ref={kindRef}
              required
              value={values.interaction_kind}
              onChange={(e) => set("interaction_kind", e.target.value)}
              className="mt-1 w-full rounded-md border border-rule bg-paper px-2.5 py-1.5 text-sm text-ink"
            >
              <option value="">Choose what happened…</option>
              {options.interactionKinds.map((kind) => (
                <option key={kind.value} value={kind.value}>
                  {kind.label}
                </option>
              ))}
            </select>
          </label>

          <label className="block">
            <span className="code-tag">When</span>
            <input
              ref={whenRef}
              type="month"
              required
              value={values.interaction_at.slice(0, 7)}
              /*
                Stored as a date, collected and displayed as a month. A full
                date plus a named author plus a named firm identifies the other
                side of the table on a campus this size, and the day of the
                month is not something anyone reads this for.
              */
              onChange={(e) => set("interaction_at", e.target.value ? `${e.target.value}-01` : "")}
              className="mt-1 w-full rounded-md border border-rule bg-paper px-2.5 py-1.5 text-sm text-ink"
            />
          </label>
        </div>

        {options.projects.length > 0 && (
          <label className="mt-3 block">
            <span className="code-tag">Which of your projects (optional)</span>
            <select
              value={values.project_id}
              onChange={(e) => set("project_id", e.target.value)}
              className="mt-1 w-full rounded-md border border-rule bg-paper px-2.5 py-1.5 text-sm text-ink"
            >
              <option value="">Not tied to a listed project</option>
              {options.projects.map((project) => (
                <option key={project.value} value={project.value}>
                  {project.label}
                </option>
              ))}
            </select>
          </label>
        )}
      </fieldset>

      <fieldset className="mt-5 border-t border-rule-soft pt-4">
        <legend className="label-eyebrow">How it went</legend>

        <div className="mt-2">
          <ScoreInput
            label="Overall"
            required
            firstInputRef={overallRef}
            value={values.overall}
            onChange={(value) => set("overall", value)}
          />
        </div>

        <div className="mt-3 grid gap-2.5 border-t border-rule-soft pt-3">
          {options.axes.map((axis) => (
            <ScoreInput
              key={axis.value}
              label={axis.label}
              value={(values[axis.value as keyof typeof values] as number) ?? 0}
              onChange={(value) => set(axis.value as keyof typeof values, value as never)}
            />
          ))}
          {/* Prose in the sans face. `code-tag` is the mono voice this design
              system reserves for typed data — cohort codes, counts — and a full
              sentence set in it reads as machine output and at 11px. */}
          <p className="text-xs text-muted">
            Leave any of these blank if you never saw that side of it.
          </p>
        </div>

        <label className="mt-4 flex items-center gap-2 text-sm text-ink-soft">
          <input
            type="checkbox"
            checked={values.would_work_with_again === true}
            onChange={(e) => set("would_work_with_again", e.target.checked ? true : false)}
            className="size-4 rounded border-rule"
          />
          I would work with them again
        </label>
      </fieldset>

      <fieldset className="mt-5 border-t border-rule-soft pt-4">
        <legend className="label-eyebrow">What the next founder should know</legend>

        {/*
          The one mitigation that works for the free-text field, stated where it
          is read rather than buried in the privacy notice.
        */}
        <p className="mt-2 rounded-md border border-signal-rule bg-signal-bg px-3 py-2 text-xs leading-relaxed text-signal">
          Write about the firm, not about a person. Naming the partner who
          replied — or did not — makes this a public statement about someone who
          has no account here and no way to answer it. Describe what was done,
          not who did it.
        </p>

        <textarea
          rows={5}
          maxLength={options.maxBody}
          value={values.body}
          onChange={(e) => set("body", e.target.value)}
          placeholder="Four weeks between the first meeting and a decision, and the diligence questions were specific and useful."
          className="mt-2 w-full rounded-md border border-rule bg-paper px-3 py-2 text-sm leading-relaxed text-ink"
        />
        {/*
          Announced, but only near the ceiling. A live region that fires on
          every keystroke is worse than none — it would read the count over the
          user's own typing for two thousand characters.
        */}
        <p className="code-tag mt-1 text-right" aria-live="polite">
          {values.body.length > options.maxBody - 200
            ? `${options.maxBody - values.body.length} characters left`
            : `${values.body.length} / ${options.maxBody}`}
        </p>
      </fieldset>

      {needsConsent && (
        <label className="mt-4 flex items-start gap-2 rounded-md border border-rule bg-paper px-3 py-2.5 text-sm text-ink-soft">
          <input
            type="checkbox"
            ref={consentRef}
            checked={form.data.consent === true}
            onChange={(e) => form.setData("consent", e.target.checked)}
            className="mt-0.5 size-4 rounded"
          />
          <span>
            Publish my ratings under my name, visible to signed-in members. I can
            withdraw this at any time in Privacy settings, which hides them
            immediately.
          </span>
        </label>
      )}

      {Object.entries(form.errors).length > 0 && (
        <ul className="mt-4 rounded-md border border-danger bg-danger-bg px-3 py-2 text-sm text-danger">
          {Object.entries(form.errors).map(([field, message]) => (
            <li key={field}>{String(message)}</li>
          ))}
        </ul>
      )}

      {/*
        Raised only after a real attempt, so the form does not scold somebody
        who has not finished filling it in yet. Focus has already moved to the
        first missing control by the time this renders.
      */}
      {attempted && missing.length > 0 && (
        <div
          id={summaryId}
          role="alert"
          className="mt-4 rounded-md border border-danger bg-danger-bg px-3 py-2 text-sm text-danger"
        >
          Still needed before this can be added:{" "}
          {missing.map((m) => m.label).join(", ")}.
        </div>
      )}

      <div className="mt-5 flex items-center gap-3 border-t border-rule-soft pt-4">
        <button
          type="submit"
          disabled={form.processing}
          aria-describedby={attempted && missing.length > 0 ? summaryId : undefined}
          className="rounded-lg bg-ink px-4 py-2 text-sm font-medium text-paper transition enabled:hover:bg-ink-soft disabled:opacity-40"
        >
          {existing ? "Save changes" : "Add my account"}
        </button>

        {onCancel && (
          <button type="button" onClick={onCancel} className="text-sm text-muted hover:text-ink">
            Cancel
          </button>
        )}
      </div>
    </form>
  );
}

function scoreFor(rating: RatingPayload | undefined, axis: string): number {
  return rating?.scores.find((score) => score.axis === axis)?.value ?? 0;
}

/**
 * A 1–5 radio group, not a star widget. Each option is a real radio input so it
 * is reachable by keyboard and announced with its value; the visual treatment
 * is the label.
 */
function ScoreInput({
  label,
  value,
  onChange,
  required = false,
  firstInputRef,
}: {
  label: string;
  value: number;
  onChange: (value: number) => void;
  required?: boolean;
  /** Lets the form move focus here when this is the first thing missing. */
  firstInputRef?: React.Ref<HTMLInputElement>;
}) {
  const name = `score-${label.toLowerCase().replace(/\s+/g, "-")}`;

  /*
    Stacked below `sm`, side-by-side above it.

    The previous `flex-wrap` looked fine until a label was long enough to wrap —
    "Helpfulness after the cheque" did, at 375px, and its buttons dropped to the
    left edge while the four rows above stayed right-aligned. One row breaking a
    column that the others keep is worse than no column at all, so the layout
    now changes for every row at once or for none.
  */
  return (
    <div className="flex flex-col gap-1.5 sm:flex-row sm:items-center sm:justify-between sm:gap-2">
      <span className="text-sm text-ink-soft">
        {label}
        {required && (
          <span className="text-danger" aria-hidden="true">
            {" "}
            *
          </span>
        )}
        {required && <span className="sr-only"> (required)</span>}
      </span>

      <div
        role="radiogroup"
        aria-label={label}
        aria-required={required || undefined}
        className="flex items-center gap-1"
      >
        {[1, 2, 3, 4, 5].map((score) => (
          <label
            key={score}
            className={`flex size-7 cursor-pointer items-center justify-center rounded-md border font-mono text-xs tabular-nums transition ${
              value === score
                ? "border-signal bg-signal text-paper"
                : "border-rule text-muted hover:border-signal-rule"
            }`}
          >
            <input
              ref={score === 1 ? firstInputRef : undefined}
              type="radio"
              name={name}
              value={score}
              checked={value === score}
              onChange={() => onChange(score)}
              className="sr-only"
            />
            {score}
          </label>
        ))}
        {!required && value > 0 && (
          <button
            type="button"
            onClick={() => onChange(0)}
            className="code-tag ml-1 hover:text-ink"
            aria-label={`Clear ${label}`}
          >
            clear
          </button>
        )}
      </div>
    </div>
  );
}

export { SCORE_MAX };
