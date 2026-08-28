import { createInertiaApp } from "@inertiajs/react";
import type { ReactNode } from "react";
import { createRoot } from "react-dom/client";
import AppLayout, { CHROMELESS_PAGES, pageWidth } from "~/components/AppLayout";
import "~/styles/application.css";

// NOTE ON VERSIONS: @inertiajs/react is pinned to 2.x on purpose.
// The 3.x client reads the initial page from
//   <script data-page="app" type="application/json">
// whereas inertia_rails 3.22 still renders the 2.x contract,
//   <div id="app" data-page="{...}">
// Pairing gem 3.x with client 3.x produces a silently blank page — the client
// throws before `resolve` is ever called. Upgrade both together or neither.
// The negation is load-bearing. Component tests live next to their pages, and
// an unfiltered eager glob bundles them into the client build — so Vitest's
// `vi.mock`, which runs at module scope, executes in the browser and throws
// "vi is not defined" before a single page renders. Symptom: a blank page.
const pages = import.meta.glob([ "../pages/**/*.tsx", "!../pages/**/*.test.tsx" ], {
  eager: true,
});

/** Only the part of a page module this file needs to reach into. */
type PageModule = { default: { layout?: (page: ReactNode) => ReactNode } };

createInertiaApp({
  // Inertia interpolates this into a real <style> sheet (background, box-shadow
  // and border-color rules), so it can reference the token rather than pinning
  // a second copy of the hex here. It used to be #1f6feb — a blue that appeared
  // nowhere else in the palette, on the one piece of chrome shown on every
  // navigation in the app.
  progress: { color: "var(--color-signal)" },
  resolve: (name) => {
    const page = pages[`../pages/${name}.tsx`] as PageModule | undefined;
    if (!page) {
      throw new Error(
        `Inertia page not found: ${name}. Expected app/frontend/pages/${name}.tsx`,
      );
    }

    // Chrome is opt-out rather than opt-in, and deliberately so: the bug this
    // replaced was a page silently shipping without navigation, which is a
    // thing nobody notices in review. Now forgetting is the safe direction —
    // a new page gets the header, the flash strip and the freshness prompt,
    // and a page that genuinely wants none of it has to say so by name in
    // CHROMELESS_PAGES.
    if (!CHROMELESS_PAGES.has(name)) {
      page.default.layout ??= (child) => (
        <AppLayout width={pageWidth(name)}>{child}</AppLayout>
      );
    }

    return page as { default: unknown };
  },
  setup({ el, App, props }) {
    createRoot(el).render(<App {...props} />);
  },
}).catch((error: unknown) => {
  // createInertiaApp returns a promise nobody awaits. Without this handler a
  // failure renders an empty <body> with nothing in the console, which is a
  // genuinely awful thing to debug. Keep it.
  console.error("[inertia] failed to start:", error);
});
