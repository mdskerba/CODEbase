import { useForm } from "@inertiajs/react";
import TagInput from "~/components/TagInput";
import type { InvestorFormOptions } from "~/lib/investor";

export interface InvestorFormValues {
  name: string;
  kind: string;
  oneLiner: string | null;
  description: string | null;
  website: string | null;
  hqCityId: string | null;
  country: string | null;
  stages: string[];
  chequeMinEur: number | null;
  chequeMaxEur: number | null;
  sectorTags: string[];
}

/**
 * Proposing or editing an entry in the database.
 *
 * The `kind` select is the only field here with a consequence beyond display:
 * choosing "Angel investor" makes the entry a record of a natural person, and
 * natural persons are not rateable. The form says so at the point of choosing
 * rather than letting a member fill the whole thing in and discover it later.
 */
export default function InvestorForm({
  initial,
  options,
  action,
  method,
  submitLabel,
}: {
  initial: InvestorFormValues;
  options: InvestorFormOptions;
  action: string;
  method: "post" | "patch";
  submitLabel: string;
}) {
  const form = useForm({
    investor: {
      name: initial.name ?? "",
      kind: initial.kind ?? "fund",
      one_liner: initial.oneLiner ?? "",
      description: initial.description ?? "",
      website: initial.website ?? "",
      hq_city_id: initial.hqCityId ?? "",
      country: initial.country ?? "",
      stages: initial.stages ?? [],
      cheque_min_eur: initial.chequeMinEur ?? "",
      cheque_max_eur: initial.chequeMaxEur ?? "",
      sector_tags: initial.sectorTags ?? [],
    },
  });

  const values = form.data.investor;
  const rateable = options.rateableKinds.includes(values.kind);

  function set<K extends keyof typeof values>(key: K, value: (typeof values)[K]) {
    form.setData("investor", { ...values, [key]: value });
  }

  return (
    <form
      onSubmit={(e) => {
        e.preventDefault();
        form[method](action);
      }}
      className="mt-6 grid gap-5"
    >
      <label className="block">
        <span className="label-eyebrow">Name</span>
        <input
          required
          value={values.name}
          onChange={(e) => set("name", e.target.value)}
          className="mt-1 w-full rounded-md border border-rule bg-white px-3 py-2 text-sm text-ink"
        />
      </label>

      <label className="block">
        <span className="label-eyebrow">Type</span>
        <select
          value={values.kind}
          onChange={(e) => set("kind", e.target.value)}
          className="mt-1 w-full rounded-md border border-rule bg-white px-3 py-2 text-sm text-ink"
        >
          {options.kinds.map((kind) => (
            <option key={kind.value} value={kind.value}>
              {kind.label}
            </option>
          ))}
        </select>
        {!rateable && (
          <p className="mt-1.5 rounded-md border border-warn bg-warn-bg px-3 py-2 text-xs leading-relaxed text-warn">
            An individual angel is a person, not a firm. This entry will be
            listed so members can find them, but it cannot be rated — published
            accounts of a named person would be a public statement about someone
            with no account here and no way to answer it.
          </p>
        )}
      </label>

      <label className="block">
        <span className="label-eyebrow">One line</span>
        <input
          maxLength={140}
          value={values.one_liner}
          onChange={(e) => set("one_liner", e.target.value)}
          placeholder="Berlin pre-seed fund, writes the first cheque"
          className="mt-1 w-full rounded-md border border-rule bg-white px-3 py-2 text-sm text-ink"
        />
      </label>

      <label className="block">
        <span className="label-eyebrow">Website</span>
        <input
          type="url"
          value={values.website}
          onChange={(e) => set("website", e.target.value)}
          className="mt-1 w-full rounded-md border border-rule bg-white px-3 py-2 text-sm text-ink"
        />
      </label>

      <fieldset>
        <legend className="label-eyebrow">Stage</legend>
        <ul className="mt-1.5 flex flex-wrap gap-3">
          {options.stages.map((stage) => (
            <li key={stage.value}>
              <label className="flex cursor-pointer items-center gap-1.5 text-sm text-ink-soft">
                <input
                  type="checkbox"
                  checked={values.stages.includes(stage.value)}
                  onChange={(e) =>
                    set(
                      "stages",
                      e.target.checked
                        ? [...values.stages, stage.value]
                        : values.stages.filter((s) => s !== stage.value),
                    )
                  }
                  className="size-3.5 rounded border-rule"
                />
                {stage.label}
              </label>
            </li>
          ))}
        </ul>
      </fieldset>

      <div className="grid gap-3 sm:grid-cols-2">
        <label className="block">
          <span className="label-eyebrow">Cheque from (€)</span>
          <input
            type="number"
            min={0}
            step={1000}
            value={values.cheque_min_eur}
            onChange={(e) => set("cheque_min_eur", e.target.value)}
            className="mt-1 w-full rounded-md border border-rule bg-white px-3 py-2 text-sm tabular-nums text-ink"
          />
        </label>
        <label className="block">
          <span className="label-eyebrow">Cheque to (€)</span>
          <input
            type="number"
            min={0}
            step={1000}
            value={values.cheque_max_eur}
            onChange={(e) => set("cheque_max_eur", e.target.value)}
            className="mt-1 w-full rounded-md border border-rule bg-white px-3 py-2 text-sm tabular-nums text-ink"
          />
        </label>
      </div>

      <div className="grid gap-3 sm:grid-cols-2">
        <label className="block">
          <span className="label-eyebrow">Based in</span>
          <select
            value={values.hq_city_id}
            onChange={(e) => set("hq_city_id", e.target.value)}
            className="mt-1 w-full rounded-md border border-rule bg-white px-3 py-2 text-sm text-ink"
          >
            <option value="">Not sure</option>
            {options.cities.map((city) => (
              <option key={city.value} value={city.value}>
                {city.label}
              </option>
            ))}
          </select>
        </label>
        <label className="block">
          <span className="label-eyebrow">Country</span>
          <input
            value={values.country}
            onChange={(e) => set("country", e.target.value)}
            className="mt-1 w-full rounded-md border border-rule bg-white px-3 py-2 text-sm text-ink"
          />
        </label>
      </div>

      {/* The same vocabulary projects use, so a fintech investor and a fintech
          project point at the same tag row — and one merge fixes both. */}
      <TagInput
        id="investor-sectors"
        label="Sectors"
        hint="What they actually invest in. Shared with project tags, so use the suggestions where they fit."
        values={values.sector_tags}
        onChange={(next) => set("sector_tags", next)}
        suggestions={options.curatedSectors}
      />

      <label className="block">
        <span className="label-eyebrow">Anything else worth knowing</span>
        <textarea
          rows={4}
          value={values.description}
          onChange={(e) => set("description", e.target.value)}
          className="mt-1 w-full rounded-md border border-rule bg-white px-3 py-2 text-sm leading-relaxed text-ink"
        />
      </label>

      {Object.entries(form.errors).length > 0 && (
        <ul className="rounded-md border border-danger bg-danger-bg px-3 py-2 text-sm text-danger">
          {Object.entries(form.errors).map(([field, message]) => (
            <li key={field}>{String(message)}</li>
          ))}
        </ul>
      )}

      <div>
        <button
          type="submit"
          disabled={form.processing || values.name.trim() === ""}
          className="rounded-lg bg-ink px-4 py-2 text-sm font-medium text-paper transition enabled:hover:bg-ink-soft disabled:opacity-40"
        >
          {submitLabel}
        </button>
      </div>
    </form>
  );
}
