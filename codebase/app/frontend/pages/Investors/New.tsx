import { Head, Link } from "@inertiajs/react";
import InvestorForm from "~/components/InvestorForm";
import type { InvestorFormOptions } from "~/lib/investor";

export default function New({ options }: { options: InvestorFormOptions }) {
  return (
    <>
      <Head title="Suggest an investor — CODEbase" />
      <main className="mx-auto max-w-2xl px-6 pt-8 pb-12">
        <Link href="/investors" className="code-tag hover:text-ink">
          ← All investors
        </Link>

        <h1 className="mt-3 display-md text-ink">Suggest an investor</h1>
        <p className="mt-2 max-w-prose text-sm text-ink-soft">
          Facts about a firm, not an opinion about one — that comes later, and
          separately. An administrator publishes suggestions, which is what keeps
          the list from filling with duplicates and half-remembered names.
        </p>

        <InvestorForm
          initial={{
            name: "",
            kind: "fund",
            oneLiner: null,
            description: null,
            website: null,
            hqCityId: null,
            country: null,
            stages: [],
            chequeMinEur: null,
            chequeMaxEur: null,
            sectorTags: [],
          }}
          options={options}
          action="/investors"
          method="post"
          submitLabel="Send to the administrator"
        />
      </main>
    </>
  );
}
