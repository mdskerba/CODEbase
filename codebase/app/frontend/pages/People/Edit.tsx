import { Head, useForm } from "@inertiajs/react";
import TagInput from "~/components/TagInput";
import VisibilityToggle, { type VisibilityLevel } from "~/components/VisibilityToggle";

interface Option {
  value: string;
  label: string;
}

interface Props {
  form: {
    fullName: string;
    pronouns: string | null;
    programme: string | null;
    cohortId: string | null;
    graduationSemesterId: string | null;
    headline: string | null;
    bio: string | null;
    cityId: string | null;
    cityLabel: string | null;
    currentRoleTitle: string | null;
    currentRoleOrg: string | null;
    currentRoleOrgUrl: string | null;
    canHelpWith: string[];
    lookingFor: string[];
    links: Record<string, string>;
    skills: string[];
    statusHidden: boolean;
    fieldVisibility: Record<string, VisibilityLevel>;
  };
  options: {
    programmes: Option[];
    semesters: Option[];
    lookingFor: Option[];
    curatedSkills: string[];
    maxCanHelpWith: number;
  };
}

const LINK_KINDS = ["github", "linkedin", "website", "portfolio"] as const;

export default function Edit({ form: initial, options }: Props) {
  const form = useForm({
    full_name: initial.fullName ?? "",
    pronouns: initial.pronouns ?? "",
    programme: initial.programme ?? "",
    cohort_id: initial.cohortId ?? "",
    graduation_semester_id: initial.graduationSemesterId ?? "",
    headline: initial.headline ?? "",
    bio: initial.bio ?? "",
    current_role_title: initial.currentRoleTitle ?? "",
    current_role_org: initial.currentRoleOrg ?? "",
    current_role_org_url: initial.currentRoleOrgUrl ?? "",
    can_help_with: initial.canHelpWith ?? [],
    looking_for: initial.lookingFor ?? [],
    skills: initial.skills ?? [],
    links: initial.links ?? {},
    status_hidden: initial.statusHidden ?? false,
    field_visibility: initial.fieldVisibility ?? {},
  });

  function visibility(field: string): VisibilityLevel {
    return form.data.field_visibility[field] ?? "all_members";
  }

  function setVisibility(field: string, level: VisibilityLevel) {
    form.setData("field_visibility", { ...form.data.field_visibility, [field]: level });
  }

  function submit(event: React.FormEvent) {
    event.preventDefault();
    form.transform((data) => ({ profile: data }));
    form.patch("/profile");
  }

  return (
    <>
      <Head title="Edit your profile — CODEbase" />
      <main className="mx-auto max-w-2xl px-6 pt-8 pb-12">
        <h1 className="text-2xl font-semibold tracking-tight">Edit your profile</h1>
        <p className="mt-2 text-sm text-slate-600">
          Every optional field has its own visibility control. Hidden means hidden — the
          field is not shown to anyone else and cannot be found by searching it.
        </p>

        <div className="mt-8">
        </div>

        <form onSubmit={submit} className="space-y-10">
          <Group title="Basics">
            <Row label="Name" htmlFor="full_name">
              <Text id="full_name" form={form} name="full_name" />
            </Row>
            <Row label="Pronouns" htmlFor="pronouns" field="pronouns" visibility={visibility} setVisibility={setVisibility}>
              <Text id="pronouns" form={form} name="pronouns" />
            </Row>
            <Row label="Headline" htmlFor="headline" field="headline" visibility={visibility} setVisibility={setVisibility}
              hint="What you are working on now, in 120 characters.">
              <Text id="headline" form={form} name="headline" maxLength={120} />
            </Row>
            <Row label="About" htmlFor="bio" field="bio" visibility={visibility} setVisibility={setVisibility}>
              <textarea
                id="bio"
                rows={5}
                maxLength={2000}
                value={form.data.bio}
                onChange={(event) => form.setData("bio", event.target.value)}
                className="w-full rounded-lg border border-slate-300 px-3 py-2 text-sm focus:border-blue-600 focus:outline-none focus:ring-1 focus:ring-blue-600"
              />
            </Row>
          </Group>

          <Group title="At CODE">
            <Row label="Programme" htmlFor="programme" field="programme" visibility={visibility} setVisibility={setVisibility}>
              <SelectField id="programme" form={form} name="programme" options={options.programmes} placeholder="Not set" />
            </Row>
            <Row label="Intake semester" htmlFor="cohort_id" field="cohort" visibility={visibility} setVisibility={setVisibility}>
              <SelectField id="cohort_id" form={form} name="cohort_id" options={options.semesters} placeholder="Not set" />
            </Row>
            <Row label="Graduation semester" htmlFor="graduation_semester_id" field="graduation_semester"
              visibility={visibility} setVisibility={setVisibility}>
              <SelectField id="graduation_semester_id" form={form} name="graduation_semester_id"
                options={options.semesters} placeholder="Not set" />
            </Row>

            {/*
              Story 14: someone who left without graduating must be able to keep
              their status off the profile entirely. This is a separate switch
              rather than a visibility level because it is about publishing a
              sensitive fact, not about which audience sees it.
            */}
            <label className="flex items-start gap-3 rounded-lg bg-slate-50 p-3">
              <input
                type="checkbox"
                checked={form.data.status_hidden}
                onChange={(event) => form.setData("status_hidden", event.target.checked)}
                className="mt-0.5 size-4 rounded border-slate-400 text-slate-900 focus:ring-blue-600"
              />
              <span className="text-sm text-slate-700">
                Don't show whether I'm a student or an alumnus
              </span>
            </label>
          </Group>

          <Group title="Now">
            <Row label="Role" htmlFor="current_role_title" field="current_role"
              visibility={visibility} setVisibility={setVisibility}>
              <div className="grid gap-3 sm:grid-cols-2">
                <Text id="current_role_title" form={form} name="current_role_title" placeholder="Title" />
                <Text id="current_role_org" form={form} name="current_role_org" placeholder="Organisation" />
              </div>
            </Row>
          </Group>

          <Group title="What you can be asked about">
            <div>
              <TagInput
                id="can_help_with"
                label="I can help with"
                hint="Up to five, in your own words. This is what makes you findable for a real question."
                values={form.data.can_help_with}
                onChange={(v) => form.setData("can_help_with", v)}
                max={options.maxCanHelpWith}
              />
              <VisibilityToggle field="can_help_with" value={visibility("can_help_with")}
                onChange={(l) => setVisibility("can_help_with", l)} />
            </div>

            <div>
              <TagInput
                id="skills"
                label="Skills"
                values={form.data.skills}
                onChange={(v) => form.setData("skills", v)}
                suggestions={options.curatedSkills}
              />
              <VisibilityToggle field="skills" value={visibility("skills")}
                onChange={(l) => setVisibility("skills", l)} />
            </div>

            <fieldset>
              <legend className="text-sm font-medium text-slate-900">I'm looking for</legend>
              <div className="mt-2 flex flex-wrap gap-2">
                {options.lookingFor.map((option) => {
                  const selected = form.data.looking_for.includes(option.value);
                  return (
                    <button
                      key={option.value}
                      type="button"
                      aria-pressed={selected}
                      onClick={() =>
                        form.setData(
                          "looking_for",
                          selected
                            ? form.data.looking_for.filter((v) => v !== option.value)
                            : [...form.data.looking_for, option.value],
                        )
                      }
                      className={`rounded-full border px-3 py-1 text-sm transition focus:outline-none focus-visible:ring-2 focus-visible:ring-blue-600 ${
                        selected
                          ? "border-slate-900 bg-slate-900 text-white"
                          : "border-slate-300 text-slate-700 hover:border-slate-900"
                      }`}
                    >
                      {option.label}
                    </button>
                  );
                })}
              </div>
              <VisibilityToggle field="looking_for" value={visibility("looking_for")}
                onChange={(l) => setVisibility("looking_for", l)} />
            </fieldset>
          </Group>

          <Group title="Links">
            {/* Each link toggles independently, per P0-2's "per-field toggle". */}
            {LINK_KINDS.map((kind) => (
              <div key={kind}>
                <label htmlFor={`link-${kind}`} className="block text-sm font-medium capitalize text-slate-900">
                  {kind}
                </label>
                <input
                  id={`link-${kind}`}
                  type="url"
                  value={form.data.links[kind] ?? ""}
                  onChange={(event) =>
                    form.setData("links", { ...form.data.links, [kind]: event.target.value })
                  }
                  className="mt-2 w-full rounded-lg border border-slate-300 px-3 py-2 text-sm focus:border-blue-600 focus:outline-none focus:ring-1 focus:ring-blue-600"
                />
                <VisibilityToggle field={`links.${kind}`} value={visibility(`links.${kind}`)}
                  onChange={(l) => setVisibility(`links.${kind}`, l)} />
              </div>
            ))}
          </Group>

          <div className="flex items-center gap-3 border-t border-slate-200 pt-6">
            <button
              type="submit"
              disabled={form.processing}
              className="rounded-lg bg-slate-900 px-4 py-2 text-sm font-medium text-white transition hover:bg-slate-800 disabled:opacity-50"
            >
              {form.processing ? "Saving…" : "Save profile"}
            </button>
          </div>
        </form>
      </main>
    </>
  );
}

function Group({ title, children }: { title: string; children: React.ReactNode }) {
  return (
    <section>
      <h2 className="border-b border-slate-200 pb-2 text-xs font-medium uppercase tracking-wide text-slate-500">
        {title}
      </h2>
      <div className="mt-4 space-y-5">{children}</div>
    </section>
  );
}

function Row({
  label,
  htmlFor,
  hint,
  field,
  visibility,
  setVisibility,
  children,
}: {
  label: string;
  htmlFor: string;
  hint?: string;
  field?: string;
  visibility?: (field: string) => VisibilityLevel;
  setVisibility?: (field: string, level: VisibilityLevel) => void;
  children: React.ReactNode;
}) {
  return (
    <div>
      <label htmlFor={htmlFor} id={`${htmlFor}-label`} className="block text-sm font-medium text-slate-900">
        {label}
      </label>
      {hint && <p className="mt-1 text-xs text-slate-500">{hint}</p>}
      <div className="mt-2">{children}</div>
      {field && visibility && setVisibility && (
        <VisibilityToggle
          field={field}
          value={visibility(field)}
          onChange={(level) => setVisibility(field, level)}
          labelledBy={`${htmlFor}-label`}
        />
      )}
    </div>
  );
}

// eslint-disable-next-line @typescript-eslint/no-explicit-any
function Text({ id, form, name, ...rest }: { id: string; form: any; name: string; [key: string]: unknown }) {
  return (
    <input
      id={id}
      type="text"
      value={form.data[name] ?? ""}
      onChange={(event: React.ChangeEvent<HTMLInputElement>) => form.setData(name, event.target.value)}
      className="w-full rounded-lg border border-slate-300 px-3 py-2 text-sm focus:border-blue-600 focus:outline-none focus:ring-1 focus:ring-blue-600"
      {...rest}
    />
  );
}

function SelectField({
  id,
  form,
  name,
  options,
  placeholder,
}: {
  id: string;
  // eslint-disable-next-line @typescript-eslint/no-explicit-any
  form: any;
  name: string;
  options: Option[];
  placeholder: string;
}) {
  return (
    <select
      id={id}
      value={form.data[name] ?? ""}
      onChange={(event) => form.setData(name, event.target.value)}
      className="w-full rounded-lg border border-slate-300 bg-white px-3 py-2 text-sm focus:border-blue-600 focus:outline-none focus:ring-1 focus:ring-blue-600"
    >
      <option value="">{placeholder}</option>
      {options.map((option) => (
        <option key={option.value} value={option.value}>
          {option.label}
        </option>
      ))}
    </select>
  );
}
