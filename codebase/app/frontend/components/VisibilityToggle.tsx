export type VisibilityLevel = "all_members" | "alumni_only" | "hidden";

interface Props {
  field: string;
  value: VisibilityLevel;
  onChange: (level: VisibilityLevel) => void;
  labelledBy?: string;
}

const LEVELS: { value: VisibilityLevel; label: string; description: string }[] = [
  { value: "all_members", label: "All members", description: "Every signed-in member can see this" },
  { value: "alumni_only", label: "Alumni only", description: "Only alumni can see this" },
  { value: "hidden", label: "Hidden", description: "Only you can see this" },
];

/**
 * P0-2 AC 2: every optional field has an independent visibility toggle.
 *
 * Rendered next to the field it governs rather than collected on a separate
 * privacy page — the decision "who sees this?" is only meaningful while you can
 * see what "this" actually says.
 */
export default function VisibilityToggle({ field, value, onChange, labelledBy }: Props) {
  return (
    <fieldset className="mt-2">
      <legend className="sr-only">Who can see {field}</legend>
      <div
        role="radiogroup"
        aria-labelledby={labelledBy}
        className="inline-flex rounded-lg border border-slate-200 p-0.5"
      >
        {LEVELS.map((level) => {
          const selected = value === level.value;

          return (
            <button
              key={level.value}
              type="button"
              role="radio"
              aria-checked={selected}
              title={level.description}
              onClick={() => onChange(level.value)}
              className={`rounded-md px-2.5 py-1 text-xs transition focus:outline-none focus-visible:ring-2 focus-visible:ring-blue-600 ${
                selected
                  ? "bg-slate-900 text-white"
                  : "text-slate-600 hover:bg-slate-100 hover:text-slate-900"
              }`}
            >
              {level.label}
            </button>
          );
        })}
      </div>
    </fieldset>
  );
}
