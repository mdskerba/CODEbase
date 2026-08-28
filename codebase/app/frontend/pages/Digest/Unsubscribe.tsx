import { Head, useForm } from "@inertiajs/react";

interface Props {
  token: string | null;
  alreadyUnsubscribed?: boolean;
  invalid?: boolean;
}

export default function Unsubscribe({ token, alreadyUnsubscribed, invalid }: Props) {
  const form = useForm({});

  return (
    <>
      <Head title="Digest — CODEbase" />
      <main className="mx-auto max-w-md px-6 py-24 text-center">
        {invalid ? (
          <>
            <h1 className="text-xl font-semibold tracking-tight">This link is no longer valid</h1>
            <p className="mt-2 text-sm text-slate-600">
              It may already have been used. You can also turn the digest off in your settings.
            </p>
          </>
        ) : alreadyUnsubscribed ? (
          <>
            <h1 className="text-xl font-semibold tracking-tight">Done</h1>
            <p className="mt-2 text-sm text-slate-600">
              No more digests. Your profile and everything else is untouched — this only stops
              the email.
            </p>
          </>
        ) : (
          <>
            <h1 className="text-xl font-semibold tracking-tight">Stop the digest?</h1>
            <p className="mt-2 text-sm text-slate-600">
              You will stop receiving the roundup of new members and projects. Nothing else
              changes, and you can turn it back on in your settings whenever you like.
            </p>
            {/* POST, not a link — mail clients prefetch, and a prefetch must not unsubscribe. */}
            <button
              type="button"
              disabled={form.processing}
              onClick={() => form.post(`/digest/unsubscribe/${token}`)}
              className="mt-6 rounded-lg bg-slate-900 px-4 py-2 text-sm font-medium text-white transition hover:bg-slate-800 disabled:opacity-50"
            >
              {form.processing ? "Saving…" : "Yes, stop the digest"}
            </button>
          </>
        )}
      </main>
    </>
  );
}
