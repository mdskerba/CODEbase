import { Head, router, useForm } from "@inertiajs/react";
import Flash from "~/components/Flash";
import TagInput from "~/components/TagInput";

interface Option {
  value: string;
  label: string;
  code?: string;
}

interface Props {
  step: "identity" | "programme" | "work" | "help";
  stepNumber: number;
  totalSteps: number;
  person: {
    fullName: string;
    pronouns: string | null;
    programme: string | null;
    cohortId: string | null;
    headline: string | null;
    currentRoleTitle: string | null;
    currentRoleOrg: string | null;
    canHelpWith: string[];
    lookingFor: string[];
    skills: string[];
    completeness: number;
  };
  options: {
    programmes: Option[];
    semesters: Option[];
    lookingFor: Option[];
    curatedSkills: string[];
    maxCanHelpWith: number;
  };
}

export default function Profile({ step, stepNumber, totalSteps, person, options }: Props) {
  const form = useForm({
    full_name: person.fullName ?? "",
    pronouns: person.pronouns ?? "",
    programme: person.programme ?? "",
    cohort_id: person.cohortId ?? "",
    headline: person.headline ?? "",
    current_role_title: person.currentRoleTitle ?? "",
    current_role_org: person.currentRoleOrg ?? "",
    can_help_with: person.canHelpWith ?? [],
    looking_for: person.lookingFor ?? [],
    skills: person.skills ?? [],
  });

  function submit(event: React.FormEvent) {
    event.preventDefault();
    form.transform((data) => ({ profile: data }));
    form.patch(`/onboarding?step=${step}`);
  }

  return (
    <>
      <Head title="Set up your profile — CODEbase" />
      <main className="mx-auto max-w-lg px-6 py-12">
        <div className="flex items-center justify-between text-xs text-slate-500">
          <span>
            Step {stepNumber} of {totalSteps}
          </span>
          {/*
            P0-5 AC 1: the directory is reachable at any point. Onboarding is an
            offer, not a gate — a member who skips all of it still has a valid,
            searchable profile.
          */}
          <button
            type="button"
            onClick={() => router.post("/onboarding/finish")}
            className="underline underline-offset-4 hover:text-slate-900"
          >
            Skip and go to the directory
          </button>
        </div>

        <div
          role="progressbar"
          aria-valuenow={stepNumber}
          aria-valuemin={1}
          aria-valuemax={totalSteps}
          aria-label="Onboarding progress"
          className="mt-2 h-1 overflow-hidden rounded-full bg-slate-200"
        >
          <div
            className="h-full bg-slate-900 transition-all"
            style={{ width: `${(stepNumber / totalSteps) * 100}%` }}
          />
        </div>

        <div className="mt-8">
          <Flash />
        </div>

        <form onSubmit={submit} className="space-y-6">
          {step === "identity" && (
            <>
              <Heading
                title="Is this right?"
                hint="We pre-filled this from your Google account. Correct anything that is off."
              />
              <Field
                id="full_name"
                label="Name"
                value={form.data.full_name}
                onChange={(v) => form.setData("full_name", v)}
                error={form.errors.full_name}
              />
              <Field
                id="pronouns"
                label="Pronouns"
                optional
                hint="Free text, and entirely optional."
                value={form.data.pronouns}
                onChange={(v) => form.setData("pronouns", v)}
              />
            </>
          )}

          {step === "programme" && (
            <>
              <Heading title="Where do you fit at CODE?" />
              {/* P0-5 AC 3: chosen from a list, never free-typed. */}
              <Select
                id="programme"
                label="Programme"
                value={form.data.programme}
                onChange={(v) => form.setData("programme", v)}
                options={options.programmes}
                placeholder="Select your programme"
              />
              <Select
                id="cohort_id"
                label="Intake semester"
                value={form.data.cohort_id}
                onChange={(v) => form.setData("cohort_id", v)}
                options={options.semesters}
                placeholder="Select when you started"
              />
            </>
          )}

          {step === "work" && (
            <>
              <Heading
                title="What are you working on now?"
                hint="This is the line people read first, and it is what keeps the directory feeling alive rather than archival."
              />
              <Field
                id="headline"
                label="Headline"
                maxLength={120}
                placeholder="Building an app that helps people find a therapist"
                value={form.data.headline}
                onChange={(v) => form.setData("headline", v)}
                error={form.errors.headline}
              />
              <div className="grid gap-4 sm:grid-cols-2">
                <Field
                  id="current_role_title"
                  label="Role"
                  optional
                  value={form.data.current_role_title}
                  onChange={(v) => form.setData("current_role_title", v)}
                />
                <Field
                  id="current_role_org"
                  label="Organisation"
                  optional
                  value={form.data.current_role_org}
                  onChange={(v) => form.setData("current_role_org", v)}
                />
              </div>
            </>
          )}

          {step === "help" && (
            <>
              <Heading
                title="What can people ask you about?"
                hint="Skills are what you know. Can-help-with is what you are happy to be interrupted about — they are not the same list."
              />
              <TagInput
                id="can_help_with"
                label="I can help with"
                hint="Up to five, in your own words."
                values={form.data.can_help_with}
                onChange={(v) => form.setData("can_help_with", v)}
                max={options.maxCanHelpWith}
                placeholder="Negotiating a thesis with an industry partner"
              />
              <TagInput
                id="skills"
                label="Skills"
                values={form.data.skills}
                onChange={(v) => form.setData("skills", v)}
                suggestions={options.curatedSkills}
                placeholder="React Native, user research…"
              />
              <fieldset>
                <legend className="text-sm font-medium text-slate-900">
                  I'm looking for
                  <span className="ml-2 text-xs font-normal text-slate-500">optional</span>
                </legend>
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
              </fieldset>
            </>
          )}

          <div className="flex items-center gap-3 pt-2">
            <button
              type="submit"
              disabled={form.processing}
              className="rounded-lg bg-slate-900 px-4 py-2 text-sm font-medium text-white transition hover:bg-slate-800 disabled:opacity-50 focus:outline-none focus-visible:ring-2 focus-visible:ring-blue-600 focus-visible:ring-offset-2"
            >
              {stepNumber === totalSteps ? "Finish" : "Continue"}
            </button>
            {/* Every step is skippable (P0-5 AC 1). */}
            <button
              type="button"
              onClick={() => router.post(`/onboarding/skip?step=${step}`)}
              className="text-sm text-slate-500 underline underline-offset-4 hover:text-slate-900"
            >
              Skip this step
            </button>
          </div>
        </form>
      </main>
    </>
  );
}

function Heading({ title, hint }: { title: string; hint?: string }) {
  return (
    <div>
      <h1 className="text-xl font-semibold tracking-tight">{title}</h1>
      {hint && <p className="mt-1 text-sm text-slate-600">{hint}</p>}
    </div>
  );
}

function Field({
  id,
  label,
  value,
  onChange,
  hint,
  error,
  optional,
  maxLength,
  placeholder,
}: {
  id: string;
  label: string;
  value: string;
  onChange: (value: string) => void;
  hint?: string;
  error?: string;
  optional?: boolean;
  maxLength?: number;
  placeholder?: string;
}) {
  return (
    <div>
      <label htmlFor={id} className="block text-sm font-medium text-slate-900">
        {label}
        {optional && <span className="ml-2 text-xs font-normal text-slate-500">optional</span>}
      </label>
      {hint && <p className="mt-1 text-xs text-slate-500">{hint}</p>}
      <input
        id={id}
        type="text"
        value={value}
        maxLength={maxLength}
        placeholder={placeholder}
        aria-invalid={Boolean(error)}
        aria-describedby={error ? `${id}-error` : undefined}
        onChange={(event) => onChange(event.target.value)}
        className="mt-2 w-full rounded-lg border border-slate-300 px-3 py-2 text-sm focus:border-blue-600 focus:outline-none focus:ring-1 focus:ring-blue-600 aria-invalid:border-red-500"
      />
      {error && (
        <p id={`${id}-error`} className="mt-1 text-xs text-red-700">
          {error}
        </p>
      )}
    </div>
  );
}

function Select({
  id,
  label,
  value,
  onChange,
  options,
  placeholder,
}: {
  id: string;
  label: string;
  value: string;
  onChange: (value: string) => void;
  options: Option[];
  placeholder: string;
}) {
  return (
    <div>
      <label htmlFor={id} className="block text-sm font-medium text-slate-900">
        {label}
      </label>
      <select
        id={id}
        value={value}
        onChange={(event) => onChange(event.target.value)}
        className="mt-2 w-full rounded-lg border border-slate-300 bg-white px-3 py-2 text-sm focus:border-blue-600 focus:outline-none focus:ring-1 focus:ring-blue-600"
      >
        <option value="">{placeholder}</option>
        {options.map((option) => (
          <option key={option.value} value={option.value}>
            {option.label}
          </option>
        ))}
      </select>
    </div>
  );
}
