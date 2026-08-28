import { Head, useForm } from "@inertiajs/react";
import Flash from "~/components/Flash";
import { csrfToken } from "~/lib/types";

interface Props {
  googleEnabled: boolean;
  hostedDomain: string;
  devSignInEnabled: boolean;
}

export default function SignIn({ googleEnabled, hostedDomain, devSignInEnabled }: Props) {
  const { data, setData, post, processing } = useForm({ email: "" });

  return (
    <>
      <Head title="Sign in — CODEbase" />
      <main className="mx-auto flex min-h-dvh max-w-md flex-col justify-center px-6 py-16">
        <h1 className="text-2xl font-semibold tracking-tight">CODEbase</h1>
        <p className="mt-2 text-sm text-slate-600">
          The people and project directory for CODE University students and alumni.
        </p>

        <div className="mt-8">
          <Flash />
        </div>

        {googleEnabled && (
          <>
            {/*
              A real HTML form, not an Inertia visit. OmniAuth's request phase
              is POST-only (omniauth-rails_csrf_protection) and ends in a
              full-page redirect to Google, so Inertia has no part to play.
            */}
            <form action="/auth/google_oauth2" method="post">
              <input type="hidden" name="authenticity_token" value={csrfToken()} />
              <button
                type="submit"
                className="flex w-full items-center justify-center gap-3 rounded-lg border border-slate-300 bg-white px-4 py-2.5 text-sm font-medium text-slate-900 transition hover:bg-slate-50 focus:outline-none focus-visible:ring-2 focus-visible:ring-blue-600 focus-visible:ring-offset-2"
              >
                <GoogleMark />
                Continue with your @{hostedDomain} account
              </button>
            </form>

            <div className="my-6 flex items-center gap-3 text-xs text-slate-400">
              <hr className="flex-1 border-slate-200" />
              <span>or</span>
              <hr className="flex-1 border-slate-200" />
            </div>
          </>
        )}

        <form
          onSubmit={(event) => {
            event.preventDefault();
            post("/sign-in/link");
          }}
        >
          <label htmlFor="email" className="block text-sm font-medium text-slate-900">
            Sign in with a personal email
          </label>
          <p className="mt-1 text-xs text-slate-500">
            If you have graduated and lost your university account, use the address you
            linked to your profile. We will email you a sign-in link.
          </p>
          <input
            id="email"
            type="email"
            required
            autoComplete="email"
            value={data.email}
            onChange={(event) => setData("email", event.target.value)}
            className="mt-3 w-full rounded-lg border border-slate-300 px-3 py-2 text-sm focus:border-blue-600 focus:outline-none focus:ring-1 focus:ring-blue-600"
            placeholder="you@example.com"
          />
          <button
            type="submit"
            disabled={processing}
            className="mt-3 w-full rounded-lg bg-slate-900 px-4 py-2.5 text-sm font-medium text-white transition hover:bg-slate-800 disabled:opacity-50 focus:outline-none focus-visible:ring-2 focus-visible:ring-blue-600 focus-visible:ring-offset-2"
          >
            {processing ? "Sending…" : "Email me a sign-in link"}
          </button>
        </form>

        {!googleEnabled && (
          <p className="mt-6 rounded-lg bg-amber-50 px-4 py-3 text-xs text-amber-900">
            Google sign-in is not configured on this instance. Set GOOGLE_CLIENT_ID and
            GOOGLE_CLIENT_SECRET to enable it.
          </p>
        )}

        {devSignInEnabled && (
          <a
            href="/dev/sign-in"
            className="mt-6 block text-center text-xs text-slate-500 underline underline-offset-4 hover:text-slate-900"
          >
            Development sign-in
          </a>
        )}
      </main>
    </>
  );
}

// Inlined rather than fetched: a CDN-hosted asset would send every visitor's IP
// to a third party on the sign-in page, which is exactly what P0-9 rules out.
function GoogleMark() {
  return (
    <svg width="18" height="18" viewBox="0 0 18 18" aria-hidden="true">
      <path
        fill="#4285F4"
        d="M17.64 9.2c0-.64-.06-1.25-.16-1.84H9v3.48h4.84a4.14 4.14 0 0 1-1.8 2.72v2.26h2.92c1.7-1.57 2.68-3.88 2.68-6.62Z"
      />
      <path
        fill="#34A853"
        d="M9 18c2.43 0 4.47-.8 5.96-2.18l-2.92-2.26c-.8.54-1.84.86-3.04.86-2.34 0-4.32-1.58-5.03-3.7H.96v2.33A9 9 0 0 0 9 18Z"
      />
      <path
        fill="#FBBC05"
        d="M3.97 10.72a5.41 5.41 0 0 1 0-3.44V4.95H.96a9 9 0 0 0 0 8.1l3-2.33Z"
      />
      <path
        fill="#EA4335"
        d="M9 3.58c1.32 0 2.5.45 3.44 1.35l2.58-2.59C13.46.9 11.43 0 9 0A9 9 0 0 0 .96 4.95l3.01 2.33C4.68 5.16 6.66 3.58 9 3.58Z"
      />
    </svg>
  );
}
