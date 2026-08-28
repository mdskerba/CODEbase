import { Head, Link, router } from "@inertiajs/react";

interface SavedSearchRow {
  id: string;
  name: string;
  path: string;
  alertEnabled: boolean;
  lastAlertedAt: string | null;
}

export default function SavedSearches({
  savedSearches,
  maxSearches,
}: {
  savedSearches: SavedSearchRow[];
  maxSearches: number;
}) {
  return (
    <>
      <Head title="Saved searches — CODEbase" />
      <main className="mx-auto max-w-2xl px-6 pt-8 pb-12">
        <h1 className="text-2xl font-semibold tracking-tight">Saved searches</h1>
        <p className="mt-2 text-sm text-slate-600">
          We email you when something new matches — only genuinely new results, never the same
          ones twice. Up to {maxSearches}.
        </p>

        {savedSearches.length === 0 ? (
          <div className="mt-8 rounded-lg border border-dashed border-slate-300 px-6 py-12 text-center">
            <p className="text-sm font-medium text-slate-900">Nothing saved yet</p>
            <p className="mx-auto mt-2 max-w-sm text-sm text-slate-600">
              Run a search you would want to know about again — "anyone tagged Rust", "alumni in
              Amsterdam" — and save it from the results page.
            </p>
            <Link
              href="/"
              className="mt-4 inline-block rounded-lg bg-slate-900 px-4 py-2 text-sm font-medium text-white transition hover:bg-slate-800"
            >
              Go to the directory
            </Link>
          </div>
        ) : (
          <ul className="mt-8 divide-y divide-slate-200 border-y border-slate-200">
            {savedSearches.map((search) => (
              <li key={search.id} className="flex items-center justify-between gap-4 py-3">
                <div className="min-w-0">
                  <Link href={search.path} className="text-sm font-medium hover:underline">
                    {search.name}
                  </Link>
                  <p className="text-xs text-slate-500">
                    {search.lastAlertedAt
                      ? `Last alerted ${new Date(search.lastAlertedAt).toLocaleDateString()}`
                      : "Not alerted yet"}
                  </p>
                </div>

                <div className="flex shrink-0 items-center gap-3">
                  <label className="flex items-center gap-1.5 text-xs text-slate-600">
                    <input
                      type="checkbox"
                      checked={search.alertEnabled}
                      onChange={(event) =>
                        router.patch(`/saved_searches/${search.id}`, {
                          alert_enabled: event.target.checked,
                        })
                      }
                      className="size-3.5 rounded border-slate-400 text-slate-900 focus:ring-blue-600"
                    />
                    Email me
                  </label>
                  <button
                    type="button"
                    onClick={() => router.delete(`/saved_searches/${search.id}`)}
                    className="text-xs text-slate-500 hover:text-red-700"
                  >
                    Delete
                  </button>
                </div>
              </li>
            ))}
          </ul>
        )}
      </main>
    </>
  );
}
