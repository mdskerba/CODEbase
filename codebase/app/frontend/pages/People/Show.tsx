import { Head, Link } from "@inertiajs/react";
import ContactForm from "~/components/ContactForm";

interface PersonPayload {
  id: string;
  fullName: string;
  photoUrl?: string;
  pronouns?: string;
  headline?: string;
  bio?: string;
  programme?: string;
  cohort?: string;
  graduationSemester?: string;
  status?: string;
  city?: { name: string; country: string };
  currentRole?: { title?: string; org?: string; orgUrl?: string; since?: string };
  skills?: { slug: string; label: string }[];
  canHelpWith?: string[];
  lookingFor?: string[];
  links?: Record<string, string>;
  completeness?: number;
  isOwner?: boolean;
  mayBeOutOfDate?: boolean;
  suspended?: boolean;
}

const PROGRAMME_LABELS: Record<string, string> = {
  se: "Software Engineering",
  ddi: "Digital Design & Innovation",
  bme: "Business & Marketing Engineering",
  msc_tm: "MSc Technology & Management",
};

export default function Show({
  person,
  isSelf,
  canContact,
}: {
  person: PersonPayload;
  isSelf: boolean;
  canContact: boolean;
}) {
  return (
    <>
      <Head title={`${person.fullName} — CODEbase`} />
      <main className="mx-auto max-w-2xl px-6 pt-8 pb-12">
        {person.suspended && (
          <p className="mb-6 rounded-lg border border-red-200 bg-red-50 px-4 py-3 text-sm text-red-900">
            This profile is suspended and is not visible to members.
          </p>
        )}

        {person.mayBeOutOfDate && (
          <p className="mb-6 rounded-lg border border-amber-200 bg-amber-50 px-4 py-3 text-sm text-amber-900">
            This profile may be out of date — it has not been confirmed in over 18 months.
          </p>
        )}

        <header className="flex items-start gap-4">
          {person.photoUrl ? (
            <img
              src={person.photoUrl}
              alt=""
              className="size-16 shrink-0 rounded-full object-cover"
            />
          ) : (
            <div
              aria-hidden="true"
              className="grid size-16 shrink-0 place-items-center rounded-full bg-slate-100 text-lg font-medium text-slate-500"
            >
              {person.fullName.charAt(0)}
            </div>
          )}

          <div className="min-w-0 flex-1">
            <h1 className="text-2xl font-semibold tracking-tight">
              {person.fullName}
              {person.pronouns && (
                <span className="ml-2 text-base font-normal text-slate-500">
                  ({person.pronouns})
                </span>
              )}
            </h1>
            {person.headline && (
              <p className="mt-1 text-slate-700">{person.headline}</p>
            )}
            <p className="mt-2 flex flex-wrap gap-x-3 gap-y-1 text-sm text-slate-500">
              {person.programme && (
                <span>{PROGRAMME_LABELS[person.programme] ?? person.programme}</span>
              )}
              {person.cohort && <span>{person.cohort}</span>}
              {person.status && <span className="capitalize">{person.status}</span>}
              {person.city && (
                <span>
                  {person.city.name}, {person.city.country}
                </span>
              )}
            </p>
          </div>

          {isSelf && (
            <Link
              href="/profile/edit"
              className="shrink-0 rounded-lg border border-slate-300 px-3 py-1.5 text-sm transition hover:bg-slate-50"
            >
              Edit
            </Link>
          )}
        </header>

        {person.isOwner && person.completeness !== undefined && (
          <section className="mt-8 rounded-lg border border-slate-200 p-4">
            <div className="flex items-baseline justify-between">
              <h2 className="text-sm font-medium text-slate-900">Profile completeness</h2>
              <span className="text-sm text-slate-500">{person.completeness}%</span>
            </div>
            <div
              role="progressbar"
              aria-valuenow={person.completeness}
              aria-valuemin={0}
              aria-valuemax={100}
              aria-label="Profile completeness"
              className="mt-2 h-1.5 overflow-hidden rounded-full bg-slate-200"
            >
              <div
                className="h-full rounded-full bg-slate-900"
                style={{ width: `${person.completeness}%` }}
              />
            </div>
            <p className="mt-2 text-xs text-slate-500">Only you can see this.</p>
          </section>
        )}

        {canContact && (
          <div className="mt-8">
            <ContactForm personId={person.id} personName={person.fullName} />
          </div>
        )}

        {person.currentRole && (
          <Section title="Now">
            <p className="text-sm text-slate-700">
              {person.currentRole.title}
              {person.currentRole.title && person.currentRole.org && " at "}
              {person.currentRole.orgUrl ? (
                <a
                  href={person.currentRole.orgUrl}
                  rel="noopener noreferrer nofollow"
                  target="_blank"
                  className="underline underline-offset-4"
                >
                  {person.currentRole.org}
                </a>
              ) : (
                person.currentRole.org
              )}
            </p>
          </Section>
        )}

        {person.bio && (
          <Section title="About">
            <p className="whitespace-pre-line text-sm text-slate-700">{person.bio}</p>
          </Section>
        )}

        {/*
          can_help_with is deliberately shown above skills and styled more
          prominently. Skills are what you know; can-help-with is what you are
          willing to be interrupted about, and it is the field that makes a
          search result actionable.
        */}
        {person.canHelpWith && person.canHelpWith.length > 0 && (
          <Section title="Can help with">
            <ul className="flex flex-wrap gap-2">
              {person.canHelpWith.map((entry) => (
                <li
                  key={entry}
                  className="rounded-full bg-emerald-50 px-3 py-1 text-sm text-emerald-900"
                >
                  {entry}
                </li>
              ))}
            </ul>
          </Section>
        )}

        {person.skills && person.skills.length > 0 && (
          <Section title="Skills">
            <ul className="flex flex-wrap gap-2">
              {person.skills.map((skill) => (
                <li
                  key={skill.slug}
                  className="rounded-full bg-slate-100 px-3 py-1 text-sm text-slate-700"
                >
                  {skill.label}
                </li>
              ))}
            </ul>
          </Section>
        )}

        {person.lookingFor && person.lookingFor.length > 0 && (
          <Section title="Looking for">
            <ul className="flex flex-wrap gap-2">
              {person.lookingFor.map((entry) => (
                <li
                  key={entry}
                  className="rounded-full border border-slate-300 px-3 py-1 text-sm text-slate-700"
                >
                  {entry.replaceAll("-", " ")}
                </li>
              ))}
            </ul>
          </Section>
        )}

        {person.links && Object.keys(person.links).length > 0 && (
          <Section title="Links">
            <ul className="flex flex-wrap gap-3 text-sm">
              {Object.entries(person.links).map(([name, url]) => (
                <li key={name}>
                  <a
                    href={url}
                    rel="noopener noreferrer nofollow"
                    target="_blank"
                    className="capitalize underline underline-offset-4 hover:text-slate-600"
                  >
                    {name}
                  </a>
                </li>
              ))}
            </ul>
          </Section>
        )}
      </main>
    </>
  );
}

function Section({ title, children }: { title: string; children: React.ReactNode }) {
  return (
    <section className="mt-8">
      <h2 className="text-xs font-medium uppercase tracking-wide text-slate-500">{title}</h2>
      <div className="mt-2">{children}</div>
    </section>
  );
}
