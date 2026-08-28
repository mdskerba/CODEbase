import { Link } from "@inertiajs/react";

export interface PersonPayload {
  id: string;
  fullName: string;
  photoUrl?: string;
  headline?: string;
  programme?: string;
  cohort?: string;
  status?: string;
  city?: { name: string; country: string };
  canHelpWith?: string[];
  skills?: { slug: string; label: string }[];
  lookingFor?: string[];
  mayBeOutOfDate?: boolean;
}

const PROGRAMME_SHORT: Record<string, string> = {
  se: "SE",
  ddi: "DDI",
  bme: "BME",
  msc_tm: "MSc",
};

export default function PersonCard({
  person,
  programmeLabels,
}: {
  person: PersonPayload;
  programmeLabels: Record<string, string>;
}) {
  return (
    <article className="group grid grid-cols-[3.25rem_1fr] gap-4 border-b border-rule-soft py-4 transition-colors hover:bg-white">
      {/*
        The cohort rail. This is the signature device: WS22 is a real code that
        members use to place each other, and "two cohorts ahead" is the actual
        relationship the directory exists to serve. Setting it in mono on the
        left edge makes the list scannable by generation.
      */}
      <div className="flex flex-col items-start gap-1 pt-0.5">
        <span className="code-tag tabular-nums">{person.cohort ?? "—"}</span>
        {person.programme && (
          // Abbreviated in the rail so it stays scannable; the full programme
          // name is available on hover and to assistive technology.
          <abbr
            title={programmeLabels[person.programme] ?? person.programme}
            className="code-tag no-underline"
          >
            {PROGRAMME_SHORT[person.programme] ?? person.programme}
          </abbr>
        )}
      </div>

      <div className="min-w-0">
        <div className="flex items-baseline gap-2">
          <h3 className="text-[0.9375rem] font-semibold tracking-[-0.011em] text-ink">
            <Link
              href={`/people/${person.id}`}
              className="decoration-rule underline-offset-[3px] hover:underline"
            >
              {person.fullName}
            </Link>
          </h3>
          {person.status && (
            <span className="code-tag">{person.status}</span>
          )}
          {person.city && <span className="code-tag">{person.city.name}</span>}
          {person.mayBeOutOfDate && (
            <span
              title="Not confirmed in over 18 months"
              className="code-tag rounded-sm bg-warn-bg px-1 py-px text-warn"
            >
              stale
            </span>
          )}
        </div>

        {person.headline ? (
          <p className="mt-0.5 text-sm leading-snug text-ink-soft">{person.headline}</p>
        ) : (
          <p className="mt-0.5 text-sm italic text-muted">No headline yet</p>
        )}

        {/*
          can_help_with leads, and is the only coloured thing on the card.
          Skills say what someone knows; can-help-with says what they will
          answer a message about, and that is what makes a result actionable
          rather than merely relevant.
        */}
        {person.canHelpWith && person.canHelpWith.length > 0 && (
          <ul className="mt-2 flex flex-wrap gap-1.5">
            {person.canHelpWith.map((entry) => (
              <li
                key={entry}
                className="rounded-sm border border-signal-rule bg-signal-bg px-1.5 py-0.5 text-xs leading-5 text-signal"
              >
                {entry}
              </li>
            ))}
          </ul>
        )}

        {person.skills && person.skills.length > 0 && (
          <ul className="mt-1.5 flex flex-wrap gap-x-2.5 gap-y-1">
            {person.skills.slice(0, 6).map((skill) => (
              <li key={skill.slug} className="code-tag">
                {skill.label}
              </li>
            ))}
          </ul>
        )}
      </div>
    </article>
  );
}
