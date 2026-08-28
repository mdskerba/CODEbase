import { Link, router, usePage } from "@inertiajs/react";
import type { ReactNode } from "react";
import Flash from "~/components/Flash";
import FreshnessPrompt from "~/components/FreshnessPrompt";
import type { SharedProps } from "~/lib/types";

/**
 * The application chrome, in one place.
 *
 * It used to be written inline in Directory/Index, which meant it existed on
 * exactly one screen. Opening a person or a project left a member on a page
 * with no link anywhere — the browser's back button was the only way out of a
 * profile, and /projects had no route back to the directory at all.
 *
 * Sharing it here is also what finally delivers the intent already recorded in
 * ApplicationController: the freshness prompt is shared server-side "so a
 * member meets it wherever they happen to land", and until now the only place
 * it could land was the directory.
 */

export type PageWidth = "2xl" | "3xl" | "5xl";

const CONTAINER: Record<PageWidth, string> = {
  "2xl": "max-w-2xl",
  "3xl": "max-w-3xl",
  "5xl": "max-w-5xl",
};

/**
 * Screens that deliberately have no chrome, and why. Everything not listed
 * here gets it — see the note in entrypoints/application.tsx about why the
 * default runs this way round.
 *
 *   Auth/SignIn, Dev/SignIn   No session yet; every nav link would 302 back.
 *   Onboarding/*              A funnel with its own "skip and go to the
 *                             directory" affordance. A second, competing exit
 *                             in the corner would undercut it.
 *   Digest/*, Relay/*         Reached from an email link, by someone who may
 *                             not be signed in.
 *   Errors/NotFound           Renders for signed-out visitors too, and already
 *                             carries its own link home.
 */
export const CHROMELESS_PAGES: ReadonlySet<string> = new Set([
  "Auth/SignIn",
  "Dev/SignIn",
  "Onboarding/Consent",
  "Onboarding/Profile",
  "Digest/Unsubscribe",
  "Relay/Unsubscribe",
  "Errors/NotFound",
]);

/**
 * The chrome sits in its own container above the page, so it has to be told
 * what width to line up with. Anything unlisted is the 2xl reading measure
 * that most of the app already uses — if you change a page's max-width, change
 * it here too or the masthead will not line up with the content under it.
 */
const PAGE_WIDTHS: Record<string, PageWidth> = {
  "Directory/Index": "5xl",
  "Map/Index": "5xl",
  "Admin/Audit": "3xl",
  "Admin/Reports": "3xl",
  "Projects/Index": "3xl",
  "Investors/Index": "5xl",
  "Investors/Show": "3xl",
  "Admin/Investors": "3xl",
};

export function pageWidth(name: string): PageWidth {
  return PAGE_WIDTHS[name] ?? "2xl";
}

export default function AppLayout({
  width,
  children,
}: {
  width: PageWidth;
  children: ReactNode;
}) {
  const page = usePage<SharedProps>();
  const { currentPerson } = page.props;
  const path = page.url.split("?")[0] ?? "/";

  return (
    <>
      <div className={`mx-auto ${CONTAINER[width]} px-6 pt-10`}>
        <header className="flex flex-wrap items-baseline justify-between gap-4 border-b border-rule pb-4">
          <Link href="/" className="display-md text-ink">
            CODE<span className="text-signal">base</span>
          </Link>

          {/*
            Seven items at 11px still exceed a 375px viewport, so the nav has to
            wrap — without this the row runs to 419px and "Sign out" lands off
            the right edge, taking the whole page into horizontal scroll with it.

            "Investors" made it eight. Verified at 375px: it wraps to a third
            row and the page still does not scroll horizontally. The next item
            added here is worth measuring rather than assuming — this row is one
            entry away from being a menu.
          */}
          <nav className="flex flex-wrap items-baseline gap-x-5 gap-y-2">
            <NavLink href="/projects" path={path}>
              Projects
            </NavLink>
            <NavLink href="/investors" path={path}>
              Investors
            </NavLink>
            <NavLink href="/map" path={path}>
              Map
            </NavLink>
            <NavLink href="/saved_searches" path={path}>
              Saved
            </NavLink>
            {currentPerson && (
              // Editing your profile lives at /profile/edit rather than under
              // /people/:id, so it has to be named for the link to stay lit.
              <NavLink
                href={`/people/${currentPerson.id}`}
                path={path}
                match={[`/people/${currentPerson.id}`, "/profile"]}
              >
                {currentPerson.fullName.split(" ")[0]}
              </NavLink>
            )}
            {currentPerson?.isModerator && (
              <NavLink href="/admin/reports" path={path} match={["/admin"]}>
                Admin
              </NavLink>
            )}
            <NavLink href="/settings/privacy" path={path}>
              Privacy
            </NavLink>
            <button
              type="button"
              onClick={() => router.delete("/sign-out")}
              className="code-tag hover:text-ink"
            >
              Sign out
            </button>
          </nav>
        </header>

        {/*
          Both of these render null most of the time, and `empty:hidden` keeps
          the wrapper from leaving a gap under the rule when they do.
        */}
        <div className="mt-6 empty:hidden">
          <Flash />
          <FreshnessPrompt />
        </div>
      </div>

      {children}
    </>
  );
}

/**
 * Marking the current section only became meaningful once the nav appeared on
 * more than the one page it linked out of.
 */
function NavLink({
  href,
  path,
  match,
  children,
}: {
  href: string;
  path: string;
  /** Path prefixes that count as "in this section". Defaults to href alone. */
  match?: string[];
  children: ReactNode;
}) {
  const current = (match ?? [href]).some((prefix) =>
    prefix === "/" ? path === "/" : path === prefix || path.startsWith(`${prefix}/`),
  );

  return (
    <Link
      href={href}
      aria-current={current ? "page" : undefined}
      className={`code-tag ${current ? "text-ink" : "hover:text-ink"}`}
    >
      {children}
    </Link>
  );
}
