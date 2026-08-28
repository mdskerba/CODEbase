import { Head, router, useForm } from "@inertiajs/react";

interface ConsentState {
  key: string;
  granted: boolean;
  required: boolean;
}

interface Props {
  consents: ConsentState[];
  policyVersion: string;
  digestFrequency: string;
  blockedPeople: { id: string; name: string }[];
  pendingDeletion: boolean;
}

const PURPOSE_COPY: Record<string, { title: string; body: string }> = {
  directory_profile: {
    title: "List me in the directory",
    body: "Store my profile and show it to other signed-in members. Turning this off removes me from search immediately — it does not delete anything.",
  },
  contact_relay: {
    title: "Let members send me an introduction",
    body: "Members can send me a short message through CODEbase. My email address is never shown to them.",
  },
  digest_email: {
    title: "Send me the digest",
    body: "An occasional email about new members in my programme and new projects matching my tags.",
  },
  investor_ratings: {
    title: "Publish my investor ratings under my name",
    body: "Show the ratings I write about investors, with my name on them, to other signed-in members. Turning this off hides all of them immediately and keeps them; turning it back on makes them visible again, apart from any I withdrew myself.",
  },
};

export default function Privacy({
  consents,
  policyVersion,
  digestFrequency,
  blockedPeople,
  pendingDeletion,
}: Props) {
  const form = useForm({
    consents: Object.fromEntries(consents.map((c) => [c.key, c.granted])) as Record<string, boolean>,
    digest_frequency: digestFrequency,
  });

  return (
    <>
      <Head title="Privacy — CODEbase" />
      <main className="mx-auto max-w-2xl px-6 pt-8 pb-12">
        <h1 className="text-2xl font-semibold tracking-tight">Privacy and your data</h1>
        <p className="mt-2 text-sm text-slate-600">
          Everything here takes effect immediately, and nothing needs an administrator.
        </p>

        <form
          onSubmit={(event) => {
            event.preventDefault();
            form.patch("/settings/privacy");
          }}
        >
          <h2 className="border-b border-slate-200 pb-2 text-xs font-medium uppercase tracking-wide text-slate-500">
            What you have agreed to
          </h2>

          <ul className="mt-4 space-y-3">
            {consents.map((consent) => {
              const copy = PURPOSE_COPY[consent.key];
              return (
                <li key={consent.key}>
                  <label className="flex gap-3 rounded-lg border border-slate-200 p-4">
                    <input
                      type="checkbox"
                      checked={form.data.consents[consent.key] ?? false}
                      onChange={(event) =>
                        form.setData("consents", {
                          ...form.data.consents,
                          [consent.key]: event.target.checked,
                        })
                      }
                      className="mt-0.5 size-4 shrink-0 rounded border-slate-400 text-slate-900 focus:ring-blue-600"
                    />
                    <span>
                      <span className="block text-sm font-medium text-slate-900">
                        {copy?.title ?? consent.key}
                        {consent.required && (
                          <span className="ml-2 text-xs font-normal text-slate-500">required</span>
                        )}
                      </span>
                      <span className="mt-1 block text-sm text-slate-600">{copy?.body}</span>
                    </span>
                  </label>
                </li>
              );
            })}
          </ul>

          <div className="mt-4">
            <label htmlFor="digest_frequency" className="block text-sm font-medium text-slate-900">
              Digest frequency
            </label>
            <select
              id="digest_frequency"
              value={form.data.digest_frequency}
              onChange={(event) => form.setData("digest_frequency", event.target.value)}
              className="mt-2 rounded-lg border border-slate-300 bg-white px-3 py-2 text-sm"
            >
              <option value="default">Default for my status</option>
              <option value="weekly">Weekly</option>
              <option value="monthly">Monthly</option>
              <option value="never">Never</option>
            </select>
          </div>

          <button
            type="submit"
            disabled={form.processing}
            className="mt-6 rounded-lg bg-slate-900 px-4 py-2 text-sm font-medium text-white transition hover:bg-slate-800 disabled:opacity-50"
          >
            {form.processing ? "Saving…" : "Save"}
          </button>

          <p className="mt-2 text-xs text-slate-500">
            Privacy notice version <span className="font-mono">{policyVersion}</span>.
          </p>
        </form>

        {blockedPeople.length > 0 && (
          <section className="mt-10">
            <h2 className="border-b border-slate-200 pb-2 text-xs font-medium uppercase tracking-wide text-slate-500">
              People you have blocked
            </h2>
            <ul className="mt-3 text-sm text-slate-700">
              {blockedPeople.map((person) => (
                <li key={person.id}>{person.name}</li>
              ))}
            </ul>
          </section>
        )}

        <section className="mt-10">
          <h2 className="border-b border-slate-200 pb-2 text-xs font-medium uppercase tracking-wide text-slate-500">
            Your data
          </h2>
          <p className="mt-3 text-sm text-slate-600">
            A copy of everything we hold, including fields you have hidden from other members —
            your copy is yours.
          </p>
          <div className="mt-3 flex flex-wrap gap-3">
            <a
              href="/settings/data/export"
              className="rounded-lg border border-slate-300 px-3 py-1.5 text-sm transition hover:bg-slate-50"
            >
              Download as JSON
            </a>
            <a
              href="/settings/data/export.html"
              target="_blank"
              rel="noreferrer"
              className="rounded-lg border border-slate-300 px-3 py-1.5 text-sm transition hover:bg-slate-50"
            >
              View as a page
            </a>
          </div>
        </section>

        <section className="mt-10 rounded-lg border border-red-200 bg-red-50 p-4">
          <h2 className="text-sm font-medium text-red-900">Delete your account</h2>
          <p className="mt-2 text-sm text-red-900">
            Your profile, sign-in methods and messages are permanently deleted. Projects you
            worked on stay in the archive with your name replaced by "Former member" — the work
            belongs to the whole team, and deleting it would remove other people's record of
            what they built.
          </p>
          {pendingDeletion ? (
            <p className="mt-3 text-sm font-medium text-red-900">
              Check your email — we have sent a link to confirm. Nothing has been deleted yet.
            </p>
          ) : (
            <button
              type="button"
              onClick={() => router.post("/settings/data/delete")}
              className="mt-3 rounded-lg bg-red-700 px-4 py-2 text-sm font-medium text-white transition hover:bg-red-800"
            >
              Start deleting my account
            </button>
          )}
        </section>
      </main>
    </>
  );
}
