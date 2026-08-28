import { Head, Link, router } from "@inertiajs/react";
import { STATUS_STYLES, type ProjectPayload } from "~/lib/project";

interface Props {
  project: ProjectPayload;
  pendingInvites: { id: string; name: string }[];
}

export default function Show({ project, pendingInvites }: Props) {
  return (
    <>
      <Head title={`${project.title} — CODEbase`} />
      <main className="mx-auto max-w-2xl px-6 pt-8 pb-12">
        <header>
          <div className="flex items-start justify-between gap-4">
            <div className="min-w-0">
              <h1 className="text-2xl font-semibold tracking-tight">{project.title}</h1>
              <p className="mt-1 text-slate-700">{project.oneLiner}</p>
            </div>
            {project.canEdit && (
              <Link
                href={`/projects/${project.id}/edit`}
                className="shrink-0 rounded-lg border border-slate-300 px-3 py-1.5 text-sm transition hover:bg-slate-50"
              >
                Edit
              </Link>
            )}
          </div>

          <p className="mt-3 flex flex-wrap items-center gap-x-3 gap-y-1 text-sm text-slate-500">
            <span
              className={`rounded-full px-2 py-0.5 text-xs capitalize ${
                STATUS_STYLES[project.status] ?? "bg-slate-100"
              }`}
            >
              {project.status}
            </span>
            <span>{project.typeLabel}</span>
            {project.semesters && <span>{project.semesters}</span>}
            {project.visibility !== "all_members" && (
              <span className="rounded bg-amber-50 px-2 py-0.5 text-xs text-amber-900">
                {project.visibility === "private" ? "Members only" : "Alumni only"}
              </span>
            )}
          </p>
        </header>

        {project.description && (
          <Section title="About">
            <p className="whitespace-pre-line text-sm text-slate-700">{project.description}</p>
          </Section>
        )}

        <Section title="Team">
          <ul className="space-y-1 text-sm">
            {project.members.map((member, index) => (
              <li key={member.id ?? `anon-${index}`}>
                {member.anonymised ? (
                  // The project outlives its members: an erased account leaves
                  // the credit in place without naming anyone (P0-3 AC 4, P0-9).
                  <span className="text-slate-500 italic">{member.name}</span>
                ) : (
                  <Link href={`/people/${member.id}`} className="underline underline-offset-4">
                    {member.name}
                  </Link>
                )}
                {member.role && <span className="ml-2 text-slate-500">{member.role}</span>}
              </li>
            ))}
          </ul>

          {project.isMember && pendingInvites.length > 0 && (
            <p className="mt-3 text-xs text-slate-500">
              Awaiting confirmation: {pendingInvites.map((i) => i.name).join(", ")}. They are
              not credited until they accept.
            </p>
          )}
        </Section>

        {(project.techTags?.length || project.domainTags?.length) && (
          <Section title="Built with">
            <ul className="flex flex-wrap gap-2">
              {[...(project.techTags ?? []), ...(project.domainTags ?? [])].map((tag) => (
                <li
                  key={tag.slug}
                  className="rounded-full bg-slate-100 px-3 py-1 text-sm text-slate-700"
                >
                  {tag.label}
                </li>
              ))}
            </ul>
          </Section>
        )}

        {project.lookingFor && project.lookingFor.length > 0 && (
          <Section title="Looking for">
            <ul className="flex flex-wrap gap-2">
              {project.lookingFor.map((entry) => (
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

        {project.links && Object.keys(project.links).length > 0 && (
          <Section title="Links">
            <ul className="flex flex-wrap gap-3 text-sm">
              {Object.entries(project.links).map(([kind, url]) => (
                <li key={kind}>
                  <a
                    href={url}
                    target="_blank"
                    rel="noopener noreferrer nofollow"
                    className="capitalize underline underline-offset-4"
                  >
                    {kind}
                  </a>
                </li>
              ))}
            </ul>
          </Section>
        )}

        {project.canEdit && (
          <div className="mt-12 border-t border-slate-200 pt-6">
            <button
              type="button"
              onClick={() => {
                if (
                  confirm(
                    "Archive this project? It is hidden from the directory but not deleted, and any member can restore it.",
                  )
                ) {
                  router.delete(`/projects/${project.id}`);
                }
              }}
              className="text-sm text-red-700 underline underline-offset-4 hover:text-red-900"
            >
              Archive this project
            </button>
            <p className="mt-1 text-xs text-slate-500">
              Archiving is reversible. Projects are never permanently deleted, because the
              record belongs to the whole team.
            </p>
          </div>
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
