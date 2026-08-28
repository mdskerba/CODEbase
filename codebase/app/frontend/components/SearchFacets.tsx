export interface FacetOption {
  value: string;
  label: string;
  count: number;
}

export interface FacetGroups {
  programmes: FacetOption[];
  statuses: FacetOption[];
  cohorts: FacetOption[];
  cities: FacetOption[];
  skills: FacetOption[];
  lookingFor: FacetOption[];
  projectTypes: FacetOption[];
  projectStatuses: FacetOption[];
  tech: FacetOption[];
  domains: FacetOption[];
}

interface Props {
  facets: FacetGroups;
  active: Record<string, string[]>;
  onToggle: (facet: string, value: string) => void;
  onClear: () => void;
  hasFilters: boolean;
}

// Maps the React-side facet name to the query-string key Rails parses.
const GROUPS: { key: keyof FacetGroups; param: string; title: string }[] = [
  { key: "skills", param: "skills", title: "Skills" },
  { key: "lookingFor", param: "looking_for", title: "Looking for" },
  { key: "programmes", param: "programmes", title: "Programme" },
  { key: "cohorts", param: "cohorts", title: "Cohort" },
  { key: "statuses", param: "statuses", title: "Status" },
  { key: "cities", param: "cities", title: "City" },
  { key: "projectTypes", param: "project_types", title: "Project type" },
  { key: "projectStatuses", param: "project_status", title: "Project status" },
  { key: "tech", param: "tech", title: "Technology" },
  { key: "domains", param: "domains", title: "Domain" },
];

export default function SearchFacets({ facets, active, onToggle, onClear, hasFilters }: Props) {
  return (
    <aside className="space-y-7">
      {hasFilters && (
        <button
          type="button"
          onClick={onClear}
          className="code-tag hover:text-ink"
        >
          ← Clear filters
        </button>
      )}

      {GROUPS.map(({ key, param, title }) => {
        const options = facets[key] ?? [];
        if (options.length === 0) return null;

        const selected = active[param] ?? [];

        return (
          <fieldset key={param}>
            <legend className="label-eyebrow">{title}</legend>
            <ul className="mt-2 space-y-0.5">
              {options.map((option) => {
                const checked = selected.includes(option.value);

                return (
                  <li key={option.value}>
                    <label
                      className={`flex cursor-pointer items-baseline gap-2 py-0.5 text-sm transition-colors ${
                        checked ? "text-ink" : "text-ink-soft hover:text-ink"
                      }`}
                    >
                      <input
                        type="checkbox"
                        checked={checked}
                        onChange={() => onToggle(param, option.value)}
                        className="size-3 shrink-0 translate-y-px rounded-[2px] border-rule text-signal focus:ring-signal"
                      />
                      <span className="flex-1 leading-snug">{option.label}</span>
                      {/* Counts are typed data, so they get the mono face. */}
                      <span className="code-tag tabular-nums">{option.count}</span>
                    </label>
                  </li>
                );
              })}
            </ul>
          </fieldset>
        );
      })}
    </aside>
  );
}
