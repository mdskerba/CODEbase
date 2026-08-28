import { Head, Link } from "@inertiajs/react";
import InvestorForm, { type InvestorFormValues } from "~/components/InvestorForm";
import type { InvestorFormOptions, InvestorPayload } from "~/lib/investor";

export default function Edit({
  investor,
  form,
  options,
}: {
  investor: InvestorPayload;
  form: InvestorFormValues;
  options: InvestorFormOptions;
}) {
  return (
    <>
      <Head title={`Edit ${investor.name} — CODEbase`} />
      <main className="mx-auto max-w-2xl px-6 pt-8 pb-12">
        <Link href={`/investors/${investor.slug}`} className="code-tag hover:text-ink">
          ← {investor.name}
        </Link>

        <h1 className="mt-3 display-md text-ink">Edit {investor.name}</h1>
        <p className="mt-2 max-w-prose text-sm text-ink-soft">
          Editing the facts about a firm. The accounts members have written about
          it are theirs and are not touched here.
        </p>

        <InvestorForm
          initial={form}
          options={options}
          action={`/investors/${investor.slug}`}
          method="patch"
          submitLabel="Save changes"
        />
      </main>
    </>
  );
}
