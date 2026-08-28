import { Head, router } from "@inertiajs/react";
import Flash from "~/components/Flash";

interface DevPerson {
  id: string;
  fullName: string;
  status: string;
  roles: string[];
  email: string | null;
}

interface Props {
  people: DevPerson[];
  testAccounts: DevPerson[];
}

function PersonRow({ person }: { person: DevPerson }) {
  return (
    <button
      type="button"
      onClick={() => router.post(`/dev/sign-in/${person.id}`)}
      className="flex w-full items-center justify-between gap-4 py-3 text-left text-sm transition hover:bg-slate-50 focus:outline-none focus-visible:ring-2 focus-visible:ring-blue-600"
    >
      <span>
        <span className="font-medium text-slate-900">{person.fullName}</span>
        {person.email && (
          <span className="mt-0.5 block font-mono text-xs text-slate-500">{person.email}</span>
        )}
      </span>
      <span className="flex shrink-0 gap-2 text-xs text-slate-500">
        <span>{person.status}</span>
        {person.roles.includes("admin") && (
          <span className="rounded bg-slate-900 px-1.5 py-0.5 text-white">admin</span>
        )}
      </span>
    </button>
  );
}

export default function DevSignIn({ people, testAccounts }: Props) {
  return (
    <>
      <Head title="Development sign-in — CODEbase" />
      <main className="mx-auto max-w-xl px-6 py-16">
        <div className="rounded-lg border border-amber-300 bg-amber-50 px-4 py-3 text-sm text-amber-900">
          <strong className="font-medium">Development only.</strong> This route is not
          drawn outside the development environment, and the controller refuses to act
          even if it were.
        </div>

        <h1 className="mt-8 text-2xl font-semibold tracking-tight">Sign in as…</h1>

        <div className="mt-6">
          <Flash />
        </div>

        {testAccounts.length > 0 && (
          <section className="mt-6">
            <h2 className="text-xs font-medium uppercase tracking-wide text-slate-500">
              Test accounts
            </h2>
            <p className="mt-1 text-xs text-slate-500">
              These addresses also work in the magic-link form on{" "}
              <a href="/sign-in" className="underline">
                /sign-in
              </a>
              . Development mail is never sent — it is captured at{" "}
              <a href="/dev/mails" className="underline">
                /dev/mails
              </a>
              .
            </p>
            <ul className="mt-3 divide-y divide-slate-200 border-y border-slate-200">
              {testAccounts.map((person) => (
                <li key={person.id}>
                  <PersonRow person={person} />
                </li>
              ))}
            </ul>
          </section>
        )}

        <h2 className="mt-10 text-xs font-medium uppercase tracking-wide text-slate-500">
          Everyone else
        </h2>

        {people.length === 0 ? (
          <p className="mt-6 rounded-lg border border-slate-200 px-4 py-8 text-center text-sm text-slate-500">
            No members yet. Run <code className="font-mono">bin/rails db:demo:seed</code> to
            create some.
          </p>
        ) : (
          <ul className="mt-6 divide-y divide-slate-200 border-y border-slate-200">
            {people.map((person) => (
              <li key={person.id}>
                <PersonRow person={person} />
              </li>
            ))}
          </ul>
        )}
      </main>
    </>
  );
}
