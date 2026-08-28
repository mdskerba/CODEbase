import { usePage } from "@inertiajs/react";
import type { SharedProps } from "~/lib/types";

export default function Flash() {
  const { flash } = usePage<SharedProps>().props;
  const message = flash?.alert ?? flash?.notice;

  if (!message) return null;

  const isAlert = Boolean(flash?.alert);

  return (
    <div
      // Alerts interrupt; notices are announced when the reader gets to them.
      role={isAlert ? "alert" : "status"}
      className={`mb-6 rounded-lg border px-4 py-3 text-sm ${
        isAlert
          ? "border-red-200 bg-red-50 text-red-900"
          : "border-emerald-200 bg-emerald-50 text-emerald-900"
      }`}
    >
      {message}
    </div>
  );
}
