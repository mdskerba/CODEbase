import { Link } from "@inertiajs/react";
import type { ProjectPayload } from "~/lib/project";

const STATUS_TONE: Record<string, string> = {
  active: "text-signal",
  shipped: "text-ink",
  dormant: "text-muted",
  archived: "text-muted",
};

export default function ProjectCard({ project }: { project: ProjectPayload }) {
  return (
    <article className="group grid grid-cols-[3.25rem_1fr] gap-4 border-b border-rule-soft py-4 transition-colors hover:bg-white">
      {/* Same rail as people, carrying the semester range — a project's cohort. */}
      <div className="flex flex-col items-start gap-1 pt-0.5">
        <span className="code-tag tabular-nums">{project.semesters ?? "—"}</span>
        <span className={`code-tag ${STATUS_TONE[project.status] ?? "text-muted"}`}>
          {project.status}
        </span>
      </div>

      <div className="min-w-0">
        <div className="flex items-baseline gap-2">
          <h3 className="text-[0.9375rem] font-semibold tracking-[-0.011em] text-ink">
            <Link
              href={`/projects/${project.id}`}
              className="decoration-rule underline-offset-[3px] hover:underline"
            >
              {project.title}
            </Link>
          </h3>
          <span className="code-tag">{project.typeLabel}</span>
        </div>

        <p className="mt-0.5 text-sm leading-snug text-ink-soft">{project.oneLiner}</p>

        {/*
          Credits, including anonymised placeholders. A project whose members
          have all erased their accounts still shows the shape of its team —
          that is the archive value the PRD is after (P0-3 AC 4).
        */}
        {project.members.length > 0 && (
          <p className="mt-1.5 text-xs text-muted">
            {project.members.map((member) => member.name).join(" · ")}
          </p>
        )}

        {project.lookingFor && project.lookingFor.length > 0 && (
          <ul className="mt-2 flex flex-wrap gap-1.5">
            {project.lookingFor.map((entry) => (
              <li
                key={entry}
                className="rounded-sm border border-signal-rule bg-signal-bg px-1.5 py-0.5 text-xs leading-5 text-signal"
              >
                Wants: {entry}
              </li>
            ))}
          </ul>
        )}

        {(project.techTags?.length || project.domainTags?.length) && (
          <ul className="mt-1.5 flex flex-wrap gap-x-2.5 gap-y-1">
            {[...(project.techTags ?? []), ...(project.domainTags ?? [])]
              .slice(0, 6)
              .map((tag) => (
                <li key={tag.slug} className="code-tag">
                  {tag.label}
                </li>
              ))}
          </ul>
        )}
      </div>
    </article>
  );
}
