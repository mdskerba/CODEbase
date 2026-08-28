import { Head, Link, router } from "@inertiajs/react";

interface ReportRow {
  id: string;
  reason: string;
  reasonLabel: string;
  details: string | null;
  state: string;
  reportedAt: string;
  reporter: string | null;
  handledBy: string | null;
  target: { type: string; id: string; label: string; suspended: boolean };
}

export default function Reports({ reports, openCount }: { reports: ReportRow[]; openCount: number }) {
  return (
    <>
      <Head title="Reports — CODEbase" />
      <main className="mx-auto max-w-3xl px-6 pt-8 pb-12">
        <div className="flex items-baseline justify-between">
          <h1 className="text-2xl font-semibold tracking-tight">Reports</h1>
          <Link href="/admin/audit" className="text-sm text-slate-600 hover:text-slate-900">
            Audit log
          </Link>
        </div>
        <p className="mt-2 text-sm text-slate-600">
          {openCount} open. Suspending removes a profile from search and ends its sessions — it
          deletes nothing and is reversible.
        </p>

        {reports.length === 0 ? (
          <p className="mt-8 rounded-lg border border-dashed border-slate-300 px-6 py-12 text-center text-sm text-slate-500">
            Nothing reported.
          </p>
        ) : (
          <ul className="mt-8 space-y-3">
            {reports.map((report) => (
              <li key={report.id} className="rounded-lg border border-slate-200 p-4">
                <div className="flex items-start justify-between gap-4">
                  <div className="min-w-0">
                    <p className="text-sm font-medium text-slate-900">
                      {report.reasonLabel}
                      {report.target.suspended && (
                        <span className="ml-2 rounded bg-red-50 px-1.5 py-0.5 text-xs text-red-800">
                          suspended
                        </span>
                      )}
                    </p>
                    <p className="mt-0.5 text-sm text-slate-600">
                      {report.target.type}: {report.target.label}
                    </p>
                    {report.details && (
                      <p className="mt-2 rounded bg-slate-50 p-2 text-sm text-slate-700">
                        {report.details}
                      </p>
                    )}
                    <p className="mt-2 text-xs text-slate-500">
                      Reported by {report.reporter ?? "a member who has since left"} ·{" "}
                      {new Date(report.reportedAt).toLocaleString()}
                      {report.handledBy && ` · handled by ${report.handledBy}`}
                    </p>
                  </div>
                  <span className="shrink-0 rounded-full bg-slate-100 px-2 py-0.5 text-xs capitalize text-slate-700">
                    {report.state}
                  </span>
                </div>

                {report.state === "open" && (
                  <div className="mt-3 flex flex-wrap gap-2">
                    {report.target.type === "Person" && !report.target.suspended && (
                      <button
                        type="button"
                        onClick={() => {
                          const reason = prompt("Reason for suspending (recorded in the audit log):");
                          if (reason) {
                            router.post(`/admin/people/${report.target.id}/suspend`, { reason });
                          }
                        }}
                        className="rounded-lg bg-slate-900 px-3 py-1.5 text-sm font-medium text-white transition hover:bg-slate-800"
                      >
                        Suspend
                      </button>
                    )}
                    {report.target.type === "Person" && report.target.suspended && (
                      <button
                        type="button"
                        onClick={() => {
                          const reason = prompt("Reason for reinstating:");
                          if (reason) {
                            router.post(`/admin/people/${report.target.id}/unsuspend`, { reason });
                          }
                        }}
                        className="rounded-lg border border-slate-300 px-3 py-1.5 text-sm transition hover:bg-slate-50"
                      >
                        Reinstate
                      </button>
                    )}
                    <button
                      type="button"
                      onClick={() => {
                        const resolution = prompt("What did you do about it?");
                        router.post(`/admin/reports/${report.id}/resolve`, {
                          state: "actioned",
                          resolution,
                        });
                      }}
                      className="rounded-lg border border-slate-300 px-3 py-1.5 text-sm transition hover:bg-slate-50"
                    >
                      Mark actioned
                    </button>
                    <button
                      type="button"
                      onClick={() => {
                        const resolution = prompt("Why is there no case to answer?");
                        router.post(`/admin/reports/${report.id}/resolve`, {
                          state: "dismissed",
                          resolution,
                        });
                      }}
                      className="rounded-lg px-3 py-1.5 text-sm text-slate-600 hover:text-slate-900"
                    >
                      Dismiss
                    </button>
                  </div>
                )}
              </li>
            ))}
          </ul>
        )}
      </main>
    </>
  );
}
