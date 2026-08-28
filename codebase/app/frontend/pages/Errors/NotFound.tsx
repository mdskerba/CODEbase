import { Head, Link } from "@inertiajs/react";

/**
 * A profile the viewer may not see returns this, not a 403. "That member exists
 * but is hidden from you" is itself a fact about membership, and the directory
 * does not publish it.
 */
export default function NotFound() {
  return (
    <>
      <Head title="Not found — CODEbase" />
      <main className="mx-auto max-w-md px-6 py-24 text-center">
        <h1 className="text-2xl font-semibold tracking-tight">Not found</h1>
        <p className="mt-2 text-sm text-slate-600">
          That page does not exist, or is not available to you.
        </p>
        <Link
          href="/"
          className="mt-6 inline-block rounded-lg bg-slate-900 px-4 py-2 text-sm font-medium text-white transition hover:bg-slate-800"
        >
          Back to the directory
        </Link>
      </main>
    </>
  );
}
