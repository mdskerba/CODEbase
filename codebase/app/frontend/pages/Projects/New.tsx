import { Head } from "@inertiajs/react";
import ProjectForm, { type ProjectFormOptions } from "~/components/ProjectForm";

export default function New({ options }: { options: ProjectFormOptions }) {
  return (
    <>
      <Head title="Add a project — CODEbase" />
      <main className="mx-auto max-w-2xl px-6 pt-8 pb-12">
        <h1 className="text-2xl font-semibold tracking-tight">Add a project</h1>
        <p className="mt-2 text-sm text-slate-600">
          Finished work counts as much as current work — more, arguably. You can credit
          teammates once it exists; they confirm the credit themselves.
        </p>

        <ProjectForm
          action="/projects"
          method="post"
          submitLabel="Create project"
          options={options}
          initial={{
            title: "",
            oneLiner: "",
            description: "",
            typeOf: "study_project",
            status: "active",
            visibility: "all_members",
            startSemesterId: null,
            endSemesterId: null,
            links: {},
            lookingFor: [],
            techTags: [],
            domainTags: [],
          }}
        />
      </main>
    </>
  );
}
