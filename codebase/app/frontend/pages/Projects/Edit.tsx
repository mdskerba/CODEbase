import { Head } from "@inertiajs/react";
import ProjectForm, {
  type ProjectFormOptions,
  type ProjectFormValues,
} from "~/components/ProjectForm";
import type { ProjectPayload } from "~/lib/project";

interface Props {
  project: ProjectPayload;
  form: ProjectFormValues;
  options: ProjectFormOptions;
}

export default function Edit({ project, form, options }: Props) {
  return (
    <>
      <Head title={`Edit ${project.title} — CODEbase`} />
      <main className="mx-auto max-w-2xl px-6 pt-8 pb-12">
        <h1 className="text-2xl font-semibold tracking-tight">Edit project</h1>

        <ProjectForm
          action={`/projects/${project.id}`}
          method="patch"
          submitLabel="Save changes"
          options={options}
          initial={form}
        />
      </main>
    </>
  );
}
