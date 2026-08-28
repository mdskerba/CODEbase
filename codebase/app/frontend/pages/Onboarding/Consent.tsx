import { Head, useForm } from "@inertiajs/react";
import Flash from "~/components/Flash";
import type { ConsentPurpose } from "~/lib/types";

interface Props {
  email: string;
  fullName: string | null;
  policyVersion: string;
  purposes: ConsentPurpose[];
}

export default function Consent({ email, fullName, policyVersion, purposes }: Props) {
  // Every optional purpose starts unchecked. Pre-ticked boxes are not consent
  // under Art. 4(11), and P0-8 AC 1 says so explicitly for the digest.
  const form = useForm<Record<string, boolean>>(
    Object.fromEntries(purposes.map((purpose) => [purpose.key, false])),
  );
  const { data, setData, processing } = form;

  const required = purposes.filter((purpose) => purpose.required);
  const canSubmit = required.every((purpose) => data[purpose.key]);

  return (
    <>
      <Head title="Before we create your profile — CODEbase" />
      <main className="mx-auto max-w-xl px-6 py-16">
        <h1 className="text-2xl font-semibold tracking-tight">
          Before we create your profile
        </h1>
        <p className="mt-3 text-sm text-slate-600">
          You are signed in as <strong className="font-medium">{email}</strong>
          {fullName ? ` (${fullName})` : ""}. Nothing has been saved yet — we do not
          store anything about you until you choose what you are agreeing to.
        </p>

        <div className="mt-8">
          <Flash />
        </div>

        <form
          onSubmit={(event) => {
            event.preventDefault();
            // Rails reads these under params[:consents]. `transform` is a method
            // on the form, applied to the payload just before it is sent.
            form.transform((values) => ({ consents: values }));
            form.post("/onboarding/consent");
          }}
        >
          <ul className="space-y-4">
            {purposes.map((purpose) => (
              <li key={purpose.key}>
                <label className="flex cursor-pointer gap-3 rounded-lg border border-slate-200 p-4 transition hover:border-slate-300 has-checked:border-slate-900 has-checked:bg-slate-50">
                  <input
                    type="checkbox"
                    checked={data[purpose.key] ?? false}
                    onChange={(event) => setData(purpose.key, event.target.checked)}
                    className="mt-0.5 size-4 shrink-0 rounded border-slate-400 text-slate-900 focus:ring-blue-600"
                  />
                  <span>
                    <span className="block text-sm font-medium text-slate-900">
                      {purpose.title}
                      {purpose.required && (
                        <span className="ml-2 text-xs font-normal text-slate-500">
                          required
                        </span>
                      )}
                    </span>
                    <span className="mt-1 block text-sm text-slate-600">{purpose.body}</span>
                  </span>
                </label>
              </li>
            ))}
          </ul>

          <p className="mt-6 text-xs text-slate-500">
            You can change any of these at any time in your settings, and you can export
            or permanently delete everything we hold about you yourself. This is version{" "}
            <span className="font-mono">{policyVersion}</span> of the privacy notice.
          </p>

          <button
            type="submit"
            disabled={!canSubmit || processing}
            className="mt-6 w-full rounded-lg bg-slate-900 px-4 py-2.5 text-sm font-medium text-white transition hover:bg-slate-800 disabled:cursor-not-allowed disabled:opacity-40 focus:outline-none focus-visible:ring-2 focus-visible:ring-blue-600 focus-visible:ring-offset-2"
          >
            {processing ? "Creating your profile…" : "Create my profile"}
          </button>

          {!canSubmit && (
            <p className="mt-3 text-center text-xs text-slate-500">
              A profile cannot be created without the required consent above.
            </p>
          )}
        </form>
      </main>
    </>
  );
}
