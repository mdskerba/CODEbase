import { useForm } from "@inertiajs/react";
import { useState } from "react";

interface Props {
  personId: string;
  personName: string;
}

const MAX_BODY = 500;

/**
 * P0-6, and deliberately not a messaging UI.
 *
 * One message, no thread, no reply view, and no delivery state — the PRD is
 * explicit that the conversation is supposed to leave the platform so that v1
 * does not acquire an inbox, a moderation queue and a notification system.
 */
export default function ContactForm({ personId, personName }: Props) {
  const [open, setOpen] = useState(false);
  const form = useForm({ body: "" });
  const remaining = MAX_BODY - form.data.body.length;

  if (!open) {
    return (
      <button
        type="button"
        onClick={() => setOpen(true)}
        className="rounded-lg bg-slate-900 px-4 py-2 text-sm font-medium text-white transition hover:bg-slate-800"
      >
        Ask for an introduction
      </button>
    );
  }

  return (
    <form
      onSubmit={(event) => {
        event.preventDefault();
        form.post(`/people/${personId}/contact`, { onSuccess: () => setOpen(false) });
      }}
      className="rounded-lg border border-slate-200 p-4"
    >
      <label htmlFor="contact-body" className="block text-sm font-medium text-slate-900">
        Message to {personName}
      </label>
      <p className="mt-1 text-xs text-slate-500">
        We send this to them by email along with a link to your profile. We do not give you
        their address — if they want to reply, they will, and that is their call.
      </p>
      <textarea
        id="contact-body"
        rows={5}
        maxLength={MAX_BODY}
        value={form.data.body}
        onChange={(event) => form.setData("body", event.target.value)}
        placeholder="Say who you are and what you are actually asking. Specific beats polite."
        className="mt-2 w-full rounded-lg border border-slate-300 px-3 py-2 text-sm focus:border-blue-600 focus:outline-none focus:ring-1 focus:ring-blue-600"
      />
      <div className="mt-2 flex items-center justify-between">
        <span className={`text-xs ${remaining < 50 ? "text-amber-700" : "text-slate-500"}`}>
          {remaining} characters left
        </span>
        <div className="flex gap-2">
          <button
            type="button"
            onClick={() => setOpen(false)}
            className="rounded-lg px-3 py-1.5 text-sm text-slate-600 hover:text-slate-900"
          >
            Cancel
          </button>
          <button
            type="submit"
            disabled={form.processing || form.data.body.trim().length === 0}
            className="rounded-lg bg-slate-900 px-4 py-1.5 text-sm font-medium text-white transition hover:bg-slate-800 disabled:opacity-40"
          >
            {form.processing ? "Sending…" : "Send"}
          </button>
        </div>
      </div>
    </form>
  );
}
