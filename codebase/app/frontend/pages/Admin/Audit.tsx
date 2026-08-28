import { Head, Link } from "@inertiajs/react";

interface AuditEvent {
  id: string;
  action: string;
  actor: string;
  target: string | null;
  targetType: string | null;
  reason: string | null;
  at: string;
}

export default function Audit({ events }: { events: AuditEvent[] }) {
  return (
    <>
      <Head title="Audit log — CODEbase" />
      <main className="mx-auto max-w-3xl px-6 pt-8 pb-12">
        <div className="flex items-baseline justify-between">
          <h1 className="text-2xl font-semibold tracking-tight">Audit log</h1>
          <Link href="/admin/reports" className="text-sm text-slate-600 hover:text-slate-900">
            Reports
          </Link>
        </div>
        <p className="mt-2 text-sm text-slate-600">
          Every administrator action, with who did it and why. There is no edit or delete here
          because there is none in the database either — the table rejects both.
        </p>

        {events.length === 0 ? (
          <p className="mt-8 rounded-lg border border-dashed border-slate-300 px-6 py-12 text-center text-sm text-slate-500">
            Nothing has happened yet.
          </p>
        ) : (
          <div className="mt-8 overflow-x-auto">
            <table className="w-full text-sm">
              <thead>
                <tr className="border-b border-slate-200 text-left text-xs uppercase tracking-wide text-slate-500">
                  <th className="py-2 pr-3">When</th>
                  <th className="py-2 pr-3">Who</th>
                  <th className="py-2 pr-3">Did what</th>
                  <th className="py-2 pr-3">To</th>
                  <th className="py-2">Why</th>
                </tr>
              </thead>
              <tbody>
                {events.map((event) => (
                  <tr key={event.id} className="border-b border-slate-100 align-top">
                    <td className="py-2 pr-3 whitespace-nowrap text-slate-500">
                      {new Date(event.at).toLocaleString()}
                    </td>
                    <td className="py-2 pr-3">{event.actor}</td>
                    <td className="py-2 pr-3 font-mono text-xs">{event.action}</td>
                    <td className="py-2 pr-3">{event.target ?? "—"}</td>
                    <td className="py-2 text-slate-600">{event.reason ?? "—"}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </main>
    </>
  );
}
