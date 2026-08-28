import { useForm } from "@inertiajs/react";
import TagInput from "~/components/TagInput";

interface Option {
  value: string;
  label: string;
}

export interface ProjectFormOptions {
  types: Option[];
  statuses: Option[];
  visibilities: Option[];
  semesters: Option[];
  curatedTech: string[];
  curatedDomains: string[];
  linkKinds: string[];
}

export interface ProjectFormValues {
  title: string;
  oneLiner: string;
  description: string | null;
  typeOf: string;
  status: string;
  visibility: string;
  startSemesterId: string | null;
  endSemesterId: string | null;
  links: Record<string, string>;
  lookingFor: string[];
  techTags: string[];
  domainTags: string[];
}

interface Props {
  initial: ProjectFormValues;
  options: ProjectFormOptions;
  action: string;
  method: "post" | "patch";
  submitLabel: string;
}

export default function ProjectForm({ initial, options, action, method, submitLabel }: Props) {
  const form = useForm({
    title: initial.title ?? "",
    one_liner: initial.oneLiner ?? "",
    description: initial.description ?? "",
    type_of: initial.typeOf ?? "study_project",
    status: initial.status ?? "active",
    visibility: initial.visibility ?? "all_members",
    start_semester_id: initial.startSemesterId ?? "",
    end_semester_id: initial.endSemesterId ?? "",
    links: initial.links ?? {},
    looking_for: initial.lookingFor ?? [],
    tech_tags: initial.techTags ?? [],
    domain_tags: initial.domainTags ?? [],
  });

  function submit(event: React.FormEvent) {
    event.preventDefault();
    form.transform((data) => ({ project: data }));
    form[method](action);
  }

  const oneLinerRemaining = 140 - form.data.one_liner.length;

  return (
    <form onSubmit={submit} className="mt-8 space-y-6">
      <Field label="Title" htmlFor="title" error={form.errors.title}>
        <input
          id="title"
          type="text"
          value={form.data.title}
          onChange={(e) => form.setData("title", e.target.value)}
          className={inputClass}
        />
      </Field>

      <Field
        label="One-liner"
        htmlFor="one_liner"
        hint={`What it does, in a sentence. ${oneLinerRemaining} characters left.`}
        error={form.errors.one_liner}
      >
        <input
          id="one_liner"
          type="text"
          maxLength={140}
          value={form.data.one_liner}
          onChange={(e) => form.setData("one_liner", e.target.value)}
          className={inputClass}
        />
      </Field>

      <Field label="Description" htmlFor="description" hint="Optional. Markdown is fine.">
        <textarea
          id="description"
          rows={6}
          value={form.data.description}
          onChange={(e) => form.setData("description", e.target.value)}
          className={inputClass}
        />
      </Field>

      <div className="grid gap-4 sm:grid-cols-2">
        <Field label="Type" htmlFor="type_of">
          <Select id="type_of" value={form.data.type_of} options={options.types}
            onChange={(v) => form.setData("type_of", v)} />
        </Field>
        <Field label="Status" htmlFor="status">
          <Select id="status" value={form.data.status} options={options.statuses}
            onChange={(v) => form.setData("status", v)} />
        </Field>
        <Field label="Started" htmlFor="start_semester_id">
          <Select id="start_semester_id" value={form.data.start_semester_id}
            options={options.semesters} placeholder="Not set"
            onChange={(v) => form.setData("start_semester_id", v)} />
        </Field>
        <Field label="Ended" htmlFor="end_semester_id" error={form.errors.end_semester_id}>
          <Select id="end_semester_id" value={form.data.end_semester_id}
            options={options.semesters} placeholder="Still going"
            onChange={(v) => form.setData("end_semester_id", v)} />
        </Field>
      </div>

      <Field
        label="Who can see this"
        htmlFor="visibility"
        hint="A project stays in the archive even after everyone on it has left CODE."
      >
        <Select id="visibility" value={form.data.visibility} options={options.visibilities}
          onChange={(v) => form.setData("visibility", v)} />
      </Field>

      <TagInput
        id="tech_tags"
        label="Built with"
        values={form.data.tech_tags}
        onChange={(v) => form.setData("tech_tags", v)}
        suggestions={options.curatedTech}
        placeholder="React Native, PostgreSQL…"
      />

      <TagInput
        id="domain_tags"
        label="Domain"
        values={form.data.domain_tags}
        onChange={(v) => form.setData("domain_tags", v)}
        suggestions={options.curatedDomains}
        placeholder="Health, Climate, Education…"
      />

      <TagInput
        id="looking_for"
        label="Looking for"
        hint="Roles this project needs, if any."
        values={form.data.looking_for}
        onChange={(v) => form.setData("looking_for", v)}
        placeholder="A backend engineer"
      />

      <fieldset>
        <legend className="text-sm font-medium text-slate-900">Links</legend>
        <div className="mt-2 grid gap-3 sm:grid-cols-2">
          {options.linkKinds.map((kind) => (
            <div key={kind}>
              <label htmlFor={`link-${kind}`} className="block text-xs capitalize text-slate-600">
                {kind}
              </label>
              <input
                id={`link-${kind}`}
                type="url"
                value={form.data.links[kind] ?? ""}
                onChange={(e) => form.setData("links", { ...form.data.links, [kind]: e.target.value })}
                className={`${inputClass} mt-1`}
              />
            </div>
          ))}
        </div>
      </fieldset>

      <button
        type="submit"
        disabled={form.processing}
        className="rounded-lg bg-slate-900 px-4 py-2 text-sm font-medium text-white transition hover:bg-slate-800 disabled:opacity-50"
      >
        {form.processing ? "Saving…" : submitLabel}
      </button>
    </form>
  );
}

const inputClass =
  "w-full rounded-lg border border-slate-300 px-3 py-2 text-sm focus:border-blue-600 focus:outline-none focus:ring-1 focus:ring-blue-600";

function Field({
  label,
  htmlFor,
  hint,
  error,
  children,
}: {
  label: string;
  htmlFor: string;
  hint?: string;
  error?: string;
  children: React.ReactNode;
}) {
  return (
    <div>
      <label htmlFor={htmlFor} className="block text-sm font-medium text-slate-900">
        {label}
      </label>
      {hint && <p className="mt-1 text-xs text-slate-500">{hint}</p>}
      <div className="mt-2">{children}</div>
      {error && <p className="mt-1 text-xs text-red-700">{error}</p>}
    </div>
  );
}

function Select({
  id,
  value,
  options,
  onChange,
  placeholder,
}: {
  id: string;
  value: string;
  options: Option[];
  onChange: (value: string) => void;
  placeholder?: string;
}) {
  return (
    <select
      id={id}
      value={value}
      onChange={(e) => onChange(e.target.value)}
      className={`${inputClass} bg-white`}
    >
      {placeholder && <option value="">{placeholder}</option>}
      {options.map((option) => (
        <option key={option.value} value={option.value}>
          {option.label}
        </option>
      ))}
    </select>
  );
}
