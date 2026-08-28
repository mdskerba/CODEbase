import { Head, router } from "@inertiajs/react";
import { useState } from "react";
import PersonCard, { type PersonPayload } from "~/components/PersonCard";
import ProjectCard from "~/components/ProjectCard";
import SearchFacets, { type FacetGroups } from "~/components/SearchFacets";
import type { ProjectPayload } from "~/lib/project";

interface Advice {
  loosenFacet: string | null;
  loosenLabel: string | null;
  recoveredCount: number | null;
  nearestTags: { slug: string; label: string; kind: string }[];
}

interface Props {
  filters: Record<string, string | string[]>;
  people: PersonPayload[];
  projects: ProjectPayload[];
  counts: { people: number; projects: number };
  facets: FacetGroups;
  advice: Advice | null;
  programmeLabels: Record<string, string>;
}

export default function Index({
  filters,
  people,
  projects,
  counts,
  facets,
  advice,
  programmeLabels,
}: Props) {
  const [query, setQuery] = useState((filters.q as string) ?? "");

  const activeArrays: Record<string, string[]> = Object.fromEntries(
    Object.entries(filters)
      .filter(([key]) => key !== "q" && key !== "can_help_with")
      .map(([key, value]) => [key, Array.isArray(value) ? value : [value]]),
  );

  /**
   * Every filter change is a normal Rails navigation with the state in the
   * query string (AC 4), not client-side component state. That is what makes a
   * result set shareable and bookmarkable — and it is free, because Rails owns
   * the routing.
   */
  function navigate(next: Record<string, string | string[]>) {
    const clean = Object.fromEntries(
      Object.entries(next).filter(([, value]) =>
        Array.isArray(value) ? value.length > 0 : Boolean(value),
      ),
    );
    router.get("/", clean, { preserveState: true, preserveScroll: true });
  }

  function toggleFacet(facet: string, value: string) {
    const current = activeArrays[facet] ?? [];
    const next = current.includes(value)
      ? current.filter((v) => v !== value)
      : [...current, value];

    navigate({ ...filters, [facet]: next });
  }

  const hasFilters = Object.keys(filters).length > 0;
  const activeFilterCount = Object.values(activeArrays).flat().length;
  const nothingFound = people.length === 0 && projects.length === 0;

  return (
    <>
      <Head title="CODEbase" />
      <main className="mx-auto max-w-5xl px-6 pt-8 pb-10">
        {/*
          The prompt asks a question rather than labelling a box. What this
          directory is for is finding the person who has already solved your
          problem, and the field should say so.
        */}
        <form
          onSubmit={(event) => {
            event.preventDefault();
            navigate({ ...filters, q: query });
          }}
        >
          <label htmlFor="q" className="label-eyebrow">
            What do you need help with?
          </label>
          <input
            id="q"
            type="search"
            value={query}
            onChange={(event) => setQuery(event.target.value)}
            placeholder="A skill, a name, a project"
            className="mt-2 w-full border-0 border-b border-rule bg-transparent pb-2 text-lg tracking-[-0.015em] text-ink placeholder:text-muted focus:border-signal focus:outline-none focus:ring-0"
          />
        </form>

        <div className="mt-8 grid gap-10 md:grid-cols-[11rem_1fr]">
          {/*
            On a narrow screen the facet list is roughly 25 rows, which would
            put every result below the fold. Collapsed by default there, always
            open from md up where there is a column for it.
          */}
          <details className="group border-b border-rule pb-4 md:hidden" open={hasFilters}>
            <summary className="label-eyebrow cursor-pointer list-none">
              Filters
              {activeFilterCount > 0 && (
                <span className="ml-1 tabular-nums text-signal">({activeFilterCount})</span>
              )}
              <span className="ml-1 inline-block transition-transform group-open:rotate-90">›</span>
            </summary>
            <div className="mt-4">
              <SearchFacets
                facets={facets}
                active={activeArrays}
                onToggle={toggleFacet}
                onClear={() => router.get("/")}
                hasFilters={hasFilters}
              />
            </div>
          </details>

          <div className="hidden md:block">
            <SearchFacets
              facets={facets}
              active={activeArrays}
              onToggle={toggleFacet}
              onClear={() => router.get("/")}
              hasFilters={hasFilters}
            />
          </div>

          <div className="min-w-0">
            {nothingFound ? (
              <ZeroResults advice={advice} filters={filters} navigate={navigate} />
            ) : (
              <div className="space-y-10">
                {people.length > 0 && (
                  <section>
                    <h2 className="label-eyebrow border-b border-rule pb-2">
                      People <span className="tabular-nums">({counts.people})</span>
                    </h2>
                    <div>
                      {people.map((person) => (
                        <PersonCard
                          key={person.id}
                          person={person}
                          programmeLabels={programmeLabels}
                        />
                      ))}
                    </div>
                  </section>
                )}

                {projects.length > 0 && (
                  <section>
                    <h2 className="label-eyebrow border-b border-rule pb-2">
                      Projects <span className="tabular-nums">({counts.projects})</span>
                    </h2>
                    <div>
                      {projects.map((project) => (
                        <ProjectCard key={project.id} project={project} />
                      ))}
                    </div>
                  </section>
                )}
              </div>
            )}
          </div>
        </div>
      </main>
    </>
  );
}

/**
 * Story 13: "a null result should not end the session." So this names the
 * specific filter standing in the way, says what dropping it would recover, and
 * offers the nearest tags — rather than shrugging.
 */
function ZeroResults({
  advice,
  filters,
  navigate,
}: {
  advice: Advice | null;
  filters: Record<string, string | string[]>;
  navigate: (next: Record<string, string | string[]>) => void;
}) {
  return (
    <div className="border border-dashed border-rule px-6 py-14 text-center">
      <p className="text-sm font-semibold text-ink">Nothing matched that</p>

      {advice?.loosenFacet && advice.loosenLabel ? (
        <>
          <p className="mx-auto mt-2 max-w-sm text-sm leading-relaxed text-ink-soft">
            The <strong className="font-semibold text-ink">{advice.loosenLabel}</strong> filter is
            what is narrowing this down. Dropping it would show{" "}
            <span className="tabular-nums">{advice.recoveredCount}</span> result
            {advice.recoveredCount === 1 ? "" : "s"}.
          </p>
          <button
            type="button"
            onClick={() => navigate({ ...filters, [advice.loosenFacet as string]: [] })}
            className="mt-5 bg-ink px-4 py-2 text-sm font-medium text-paper transition-colors hover:bg-signal"
          >
            Drop the {advice.loosenLabel} filter
          </button>
        </>
      ) : (
        <p className="mx-auto mt-2 max-w-sm text-sm text-ink-soft">
          Try a broader search, or fewer filters.
        </p>
      )}

      {advice?.nearestTags && advice.nearestTags.length > 0 && (
        <div className="mt-8">
          <p className="label-eyebrow">Did you mean</p>
          <ul className="mt-2 flex flex-wrap justify-center gap-2">
            {advice.nearestTags.map((tag) => (
              <li key={`${tag.kind}-${tag.slug}`}>
                <button
                  type="button"
                  onClick={() => navigate({ q: tag.label })}
                  className="border border-rule px-2.5 py-1 text-sm text-ink-soft transition-colors hover:border-signal hover:text-signal"
                >
                  {tag.label}
                </button>
              </li>
            ))}
          </ul>
        </div>
      )}
    </div>
  );
}
