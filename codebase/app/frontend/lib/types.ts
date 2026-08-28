export interface CurrentPerson {
  id: string;
  fullName: string;
  status: "student" | "alumnus" | "paused";
  isAdmin: boolean;
  isModerator: boolean;
}

export interface FlashMessages {
  notice?: string;
  alert?: string;
}

export interface SharedProps {
  currentPerson: CurrentPerson | null;
  flash: FlashMessages;
  [key: string]: unknown;
}

export interface ConsentPurpose {
  key: string;
  required: boolean;
  title: string;
  body: string;
}

/**
 * Rails' CSRF token, for the handful of places that submit a real HTML form
 * rather than going through Inertia — the OmniAuth request phase in particular,
 * which must be a POST and cannot carry Inertia's headers.
 */
export function csrfToken(): string {
  return (
    document.querySelector<HTMLMetaElement>('meta[name="csrf-token"]')?.content ?? ""
  );
}
