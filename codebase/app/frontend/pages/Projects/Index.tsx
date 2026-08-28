import { Head, Link } from "@inertiajs/react";
import ProjectCard from "~/components/ProjectCard";
import type { ProjectPayload } from "~/lib/project";

export default function Index({ projects }: { projects: ProjectPayload[] }) {
  return (
    <>
      <Head title="Projects — CODEbase" />
      <main className="mx-auto max-w-3xl px-6 pt-8 pb-12">
        <div className="flex items-baseline justify-between gap-4">
          <h1 className="text-2xl font-semibold tracking-tight">Projects</h1>
          <Link
            href="/projects/new"
            className="rounded-lg bg-slate-900 px-3 py-1.5 text-sm font-medium text-white transition hover:bg-slate-800"
          >
            Add a project
          </Link>
        </div>

        {projects.length === 0 ? (
          <div className="mt-8 rounded-lg border border-dashed border-slate-300 px-6 py-12 text-center">
            <p className="text-sm font-medium text-slate-900">No projects listed yet</p>
            <p className="mx-auto mt-2 max-w-sm text-sm text-slate-600">
              This is the half of the directory that is hardest to rebuild later. Adding a
              project you have already finished takes two minutes and means the next cohort
              can find it.
            </p>
            <Link
              href="/projects/new"
              className="mt-4 inline-block rounded-lg bg-slate-900 px-4 py-2 text-sm font-medium text-white transition hover:bg-slate-800"
            >
              Add the first one
            </Link>
          </div>
        ) : (
          <div className="mt-8 grid gap-3">
            {projects.map((project) => (
              <ProjectCard key={project.id} project={project} />
            ))}
          </div>
        )}
      </main>
    </>
  );
}
