import { useMemo, useRef, useState } from "react";

interface Props {
  id: string;
  label: string;
  hint?: string;
  values: string[];
  onChange: (values: string[]) => void;
  suggestions?: string[];
  max?: number;
  placeholder?: string;
}

/**
 * Free text plus a curated vocabulary — OQ-5's "small curated seed plus free
 * text, with periodic merging". Suggestions are offered but never enforced;
 * the server normalises and dedupes whatever arrives (Tag.slugify).
 */
export default function TagInput({
  id,
  label,
  hint,
  values,
  onChange,
  suggestions = [],
  max,
  placeholder,
}: Props) {
  const [draft, setDraft] = useState("");
  const inputRef = useRef<HTMLInputElement>(null);
  const atLimit = max !== undefined && values.length >= max;

  const matches = useMemo(() => {
    const query = draft.trim().toLowerCase();
    if (query.length < 2) return [];

    const taken = new Set(values.map((value) => value.toLowerCase()));
    return suggestions
      .filter((s) => s.toLowerCase().includes(query) && !taken.has(s.toLowerCase()))
      .slice(0, 6);
  }, [draft, suggestions, values]);

  function add(value: string) {
    const trimmed = value.trim();
    if (!trimmed || atLimit) return;
    if (values.some((existing) => existing.toLowerCase() === trimmed.toLowerCase())) {
      setDraft("");
      return;
    }

    onChange([...values, trimmed]);
    setDraft("");
    inputRef.current?.focus();
  }

  function remove(index: number) {
    onChange(values.filter((_, i) => i !== index));
  }

  return (
    <div>
      <label htmlFor={id} className="block text-sm font-medium text-slate-900">
        {label}
        {max !== undefined && (
          <span className="ml-2 text-xs font-normal text-slate-500">
            {values.length} of {max}
          </span>
        )}
      </label>
      {hint && <p className="mt-1 text-xs text-slate-500">{hint}</p>}

      {values.length > 0 && (
        <ul className="mt-2 flex flex-wrap gap-2">
          {values.map((value, index) => (
            <li key={value}>
              <span className="inline-flex items-center gap-1.5 rounded-full bg-slate-100 py-1 pl-3 pr-1.5 text-sm text-slate-900">
                {value}
                <button
                  type="button"
                  onClick={() => remove(index)}
                  aria-label={`Remove ${value}`}
                  className="grid size-5 place-items-center rounded-full text-slate-500 transition hover:bg-slate-300 hover:text-slate-900 focus:outline-none focus-visible:ring-2 focus-visible:ring-blue-600"
                >
                  <span aria-hidden="true">×</span>
                </button>
              </span>
            </li>
          ))}
        </ul>
      )}

      <input
        id={id}
        ref={inputRef}
        type="text"
        value={draft}
        disabled={atLimit}
        placeholder={atLimit ? `Limit of ${max} reached` : placeholder}
        onChange={(event) => setDraft(event.target.value)}
        onKeyDown={(event) => {
          if (event.key === "Enter" || event.key === ",") {
            event.preventDefault();
            add(draft);
          } else if (event.key === "Backspace" && draft === "" && values.length > 0) {
            remove(values.length - 1);
          }
        }}
        className="mt-2 w-full rounded-lg border border-slate-300 px-3 py-2 text-sm focus:border-blue-600 focus:outline-none focus:ring-1 focus:ring-blue-600 disabled:bg-slate-50 disabled:text-slate-400"
      />

      {matches.length > 0 && (
        <ul className="mt-2 flex flex-wrap gap-2">
          {matches.map((suggestion) => (
            <li key={suggestion}>
              <button
                type="button"
                onClick={() => add(suggestion)}
                className="rounded-full border border-dashed border-slate-300 px-3 py-1 text-sm text-slate-600 transition hover:border-slate-900 hover:text-slate-900 focus:outline-none focus-visible:ring-2 focus-visible:ring-blue-600"
              >
                + {suggestion}
              </button>
            </li>
          ))}
        </ul>
      )}
    </div>
  );
}
