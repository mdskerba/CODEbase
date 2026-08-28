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
      <Head title="Introductions — CODEbase" />
      <main className="mx-auto max-w-md px-6 py-24 text-center">
        {invalid ? (
          <>
            <h1 className="text-xl font-semibold tracking-tight">This link is no longer valid</h1>
            <p className="mt-2 text-sm text-slate-600">
              It may already have been used. If you are still receiving introductions you did
              not ask for, reply to one of those emails and a person will sort it out.
            </p>
          </>
        ) : alreadyUnsubscribed ? (
          <>
            <h1 className="text-xl font-semibold tracking-tight">Done</h1>
            <p className="mt-2 text-sm text-slate-600">
              You will not receive any more introduction requests through CODEbase. Your profile
              is untouched and still findable — only the contact route is off.
            </p>
            <p className="mt-4 text-xs text-slate-500">
              You can turn it back on at any time in your settings.
            </p>
          </>
        ) : (
          <>
            <h1 className="text-xl font-semibold tracking-tight">
              Stop receiving introduction requests?
            </h1>
            <p className="mt-2 text-sm text-slate-600">
              Other members will no longer be able to send you a message through CODEbase. Your
              profile stays exactly as it is — this only turns off the contact route.
            </p>
            {/*
              A POST, not a link. Mail clients and security scanners prefetch
              URLs, and an unsubscribe that fired on GET would opt people out of
              something they never clicked.
            */}
            <button
              type="button"
              disabled={form.processing}
              onClick={() => form.post(`/relay/unsubscribe/${token}`)}
              className="mt-6 rounded-lg bg-slate-900 px-4 py-2 text-sm font-medium text-white transition hover:bg-slate-800 disabled:opacity-50"
            >
              {form.processing ? "Saving…" : "Yes, stop these emails"}
            </button>
          </>
        )}
      </main>
    </>
  );
}
