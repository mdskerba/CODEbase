import { Head, Link, router } from "@inertiajs/react";
import { useState } from "react";
import InvestorCard from "~/components/InvestorCard";
import SuggestionStatus from "~/components/SuggestionStatus";
import type { InvestorPayload, Option } from "~/lib/investor";

interface Filters {
  q: string | null;
  kinds: string[];
  stages: string[];
  sectors: string[];
  countries: string[];
  cheque: number | null;
  list: string | null;
}

interface Props {
  filters: Filters;
  investors: InvestorPayload[];
  count: number;
  lists: { id: string; slug: string; title: string; description?: string; count: number }[];
  options: {
    kinds: Option[];
    stages: Option[];
    countries: string[];
    sectors: Option[];
  };
  /**
   * Present when the query looks like a filter value — "accelerator", "seed".
   * Those words are no longer in the search index, so this is how a member who
   * typed one still reaches the whole set.
   */
  facetSuggestion?: { param: string; value: string; label: string; count: number };
  /**
   * The viewer's own suggestions, deliberately NOT mixed into the results — a
   * pending entry sitting among published ones would read as published to the
   * person who suggested it.
   */
  mySuggestions: InvestorPayload[];
  /** InvestorPresenter::MIN_RATINGS_FOR_AGGREGATE, sent by the server so the
      threshold has exactly one definition. */
  minimumForAggregate: number;
}

export default function Index({
  filters,
  investors,
  count,
  lists,
  options,
  facetSuggestion,
  mySuggestions,
  minimumForAggregate: minimum,
}: Props) {
  const [query, setQuery] = useState(filters.q ?? "");

  const activeFilterCount =
    filters.kinds.length +
    filters.stages.length +
    filters.sectors.length +
    filters.countries.length +
    (filters.cheque ? 1 : 0) +
    (filters.q ? 1 : 0) +
    // Arriving from a list chip is a filter like any other, and without
    // counting it a member who clicked one has no route back to everything.
    (filters.list ? 1 : 0);

  /** Zero results because of what was asked for, not because the shelf is bare. */
  const narrowed = activeFilterCount > 0;

  function apply(next: Partial<Record<string, string[] | string | null>>) {
    const params: Record<string, string | string[]> = {};

    const merged = {
      q: query || null,
      kind: filters.kinds,
      stage: filters.stages,
      sector: filters.sectors,
      country: filters.countries,
      cheque: filters.cheque ? String(filters.cheque) : null,
      // Carried through, so narrowing a list by stage keeps you inside the list
      // rather than silently throwing you back to all thirty-odd firms.
      list: filters.list,
      ...next,
    };

    for (const [key, value] of Object.entries(merged)) {
      if (Array.isArray(value) ? value.length > 0 : value) {
        params[key] = value as string | string[];
      }
    }

    router.get("/investors", params, { preserveState: true, preserveScroll: true });
  }

  function toggle(key: string, current: string[], value: string) {
    apply({ [key]: current.includes(value) ? current.filter((v) => v !== value) : [...current, value] });
  }

  return (
    <>
      <Head title="Investors — CODEbase" />
      <main className="mx-auto max-w-5xl px-6 pt-8 pb-12">
        <div className="flex flex-wrap items-baseline justify-between gap-4">
          <div>
            <h1 className="display-md text-ink">Investors</h1>
            <p className="mt-1 max-w-xl text-sm text-ink-soft">
              Firms, funds and programmes, with first-hand accounts from members who
              actually dealt with them. Accounts are attributed and describe firms,
              not individual people.
            </p>
          </div>
          <Link
            href="/investors/new"
            className="rounded-lg border border-rule px-3 py-1.5 text-sm font-medium text-ink transition hover:border-ink"
          >
            Suggest an investor
          </Link>
        </div>

        {mySuggestions.length > 0 && (
          <section className="mt-6">
            <h2 className="label-eyebrow">Your suggestions</h2>
            <ul className="mt-2 grid gap-2">
              {mySuggestions.map((suggestion) => (
                <li key={suggestion.id}>
                  <SuggestionStatus investor={suggestion} compact />
                </li>
              ))}
            </ul>
          </section>
        )}

        {lists.length > 0 && (
          <section className="mt-6">
            <h2 className="label-eyebrow">Curated lists</h2>
            <ul className="mt-2 flex flex-wrap gap-2">
              {lists.map((list) => {
                const active = filters.list === list.slug;

                return (
                  <li key={list.id}>
                    <Link
                      href={active ? "/investors" : `/investors?list=${list.slug}`}
                      aria-current={active ? "true" : undefined}
                      title={list.description}
                      className={`inline-flex items-baseline gap-2 rounded-md border px-3 py-1.5 text-sm transition ${
                        active
                          ? "border-signal bg-signal-bg text-signal"
                          : "border-rule bg-white text-ink hover:border-ink"
                      }`}
                    >
                      {list.title}
                      <span className="code-tag tabular-nums">{list.count}</span>
                    </Link>
                  </li>
                );
              })}
            </ul>
          </section>
        )}

        <form
          className="mt-6 flex gap-2"
          onSubmit={(e) => {
            e.preventDefault();
            apply({ q: query || null });
          }}
        >
          <input
            type="search"
            value={query}
            onChange={(e) => setQuery(e.target.value)}
            placeholder="Search by name, sector or thesis"
            className="w-full rounded-lg border border-rule bg-white px-3 py-2 text-sm text-ink"
          />
          <button
            type="submit"
            className="rounded-lg bg-ink px-4 py-2 text-sm font-medium text-paper transition hover:bg-ink-soft"
          >
            Search
          </button>
        </form>

        <div className="mt-6 grid gap-8 lg:grid-cols-[13rem_1fr]">
          <aside className="grid content-start gap-5">
            <FacetGroup
              title="Stage"
              options={options.stages}
              selected={filters.stages}
              onToggle={(value) => toggle("stage", filters.stages, value)}
            />
            <FacetGroup
              title="Type"
              options={options.kinds}
              selected={filters.kinds}
              onToggle={(value) => toggle("kind", filters.kinds, value)}
            />
            {options.sectors.length > 0 && (
              <FacetGroup
                title="Sector"
                options={options.sectors.slice(0, 12)}
                selected={filters.sectors}
                onToggle={(value) => toggle("sector", filters.sectors, value)}
              />
            )}
            {options.countries.length > 0 && (
              <FacetGroup
                title="Country"
                options={options.countries.map((c) => ({ value: c, label: c }))}
                selected={filters.countries}
                onToggle={(value) => toggle("country", filters.countries, value)}
              />
            )}
          </aside>

          <section>
            <div className="flex items-baseline justify-between gap-3">
              <p className="code-tag">
                {count} {count === 1 ? "investor" : "investors"}
              </p>
              {narrowed && (
                <button
                  type="button"
                  onClick={() => {
                    setQuery("");
                    router.get("/investors");
                  }}
                  className="code-tag hover:text-ink"
                >
                  clear {activeFilterCount} {activeFilterCount === 1 ? "filter" : "filters"}
                </button>
              )}
            </div>

            {/*
              The other half of removing kind and stage from the search index:
              a member who types one of those words gets only the firms with it
              in their name, so point at the filter that actually answers them.
            */}
            {facetSuggestion && (
              <p className="mt-2 rounded-md border border-signal-rule bg-signal-bg px-3 py-2 text-sm text-signal">
                “{facetSuggestion.label}” is a filter, not a word these firms
                write about themselves.{" "}
                <button
                  type="button"
                  onClick={() => {
                    // Clear the box too, or the search term stays visible while
                    // the results no longer come from it.
                    setQuery("");
                    apply({ q: null, [facetSuggestion.param]: [facetSuggestion.value] });
                  }}
                  className="font-medium underline underline-offset-2"
                >
                  Show all {facetSuggestion.count}
                </button>
              </p>
            )}

            {investors.length === 0 ? (
              /*
                Two different failures wearing the same empty box. Telling
                somebody who ticked four filters that the database needs their
                help is wrong and slightly insulting — there are dozens of
                entries, they just excluded all of them. Only the genuinely
                empty case gets the "suggest one" call to action.
              */
              <div className="mt-4 rounded-lg border border-dashed border-rule px-6 py-12 text-center">
                {narrowed ? (
                  <>
                    <p className="text-sm font-medium text-ink">
                      No investor matches all of those filters
                    </p>
                    <p className="mx-auto mt-2 max-w-sm text-sm text-ink-soft">
                      {activeFilterCount === 1
                        ? "There is one filter applied. Removing it will widen the search."
                        : `There are ${activeFilterCount} filters applied, and an investor has to match every one of them.`}
                    </p>
                    <button
                      type="button"
                      onClick={() => router.get("/investors")}
                      className="mt-4 inline-block rounded-lg bg-ink px-4 py-2 text-sm font-medium text-paper transition hover:bg-ink-soft"
                    >
                      Clear all filters
                    </button>
                  </>
                ) : (
                  <>
                    <p className="text-sm font-medium text-ink">No investors listed yet</p>
                    <p className="mx-auto mt-2 max-w-sm text-sm text-ink-soft">
                      The database is only as good as what members put in it. If you
                      know a firm that should be here, suggest it.
                    </p>
                    <Link
                      href="/investors/new"
                      className="mt-4 inline-block rounded-lg bg-ink px-4 py-2 text-sm font-medium text-paper transition hover:bg-ink-soft"
                    >
                      Suggest an investor
                    </Link>
                  </>
                )}
              </div>
            ) : (
              <div className="mt-2">
                {investors.map((investor) => (
                  <InvestorCard key={investor.id} investor={investor} minimum={minimum} />
                ))}
              </div>
            )}
          </section>
        </div>
      </main>
    </>
  );
}

function FacetGroup({
  title,
  options,
  selected,
  onToggle,
}: {
  title: string;
  options: Option[];
  selected: string[];
  onToggle: (value: string) => void;
}) {
  return (
    <fieldset>
      <legend className="label-eyebrow">{title}</legend>
      {/*
        `min-h-6` is 24px, the floor WCAG 2.2 SC 2.5.8 sets for a pointer
        target. These rows measured 20px: the checkbox is 14px and the label
        hugged it. The hit area is the whole row, so the cost is two pixels of
        padding either side.
      */}
      <ul className="mt-1.5 grid">
        {options.map((option) => (
          <li key={option.value}>
            <label className="flex min-h-6 cursor-pointer items-center gap-2 py-0.5 text-sm text-ink-soft hover:text-ink">
              <input
                type="checkbox"
                checked={selected.includes(option.value)}
                onChange={() => onToggle(option.value)}
                className="size-3.5 rounded"
              />
              {option.label}
            </label>
          </li>
        ))}
      </ul>
    </fieldset>
  );
}
