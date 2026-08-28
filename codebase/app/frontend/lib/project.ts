export interface ProjectTag {
  slug: string;
  label: string;
}

export interface ProjectMember {
  id?: string;
  name: string;
  role: string | null;
  anonymised: boolean;
}

export interface ProjectPayload {
  id: string;
  title: string;
  oneLiner: string;
  description?: string;
  type: string;
  typeLabel: string;
  status: string;
  semesters?: string;
  visibility: string;
  techTags?: ProjectTag[];
  domainTags?: ProjectTag[];
  links?: Record<string, string>;
  lookingFor?: string[];
  coverImageUrl?: string;
  members: ProjectMember[];
  pendingCount: number;
  isMember: boolean;
  canEdit: boolean;
}

export const STATUS_STYLES: Record<string, string> = {
  active: "bg-emerald-50 text-emerald-900",
  shipped: "bg-blue-50 text-blue-900",
  dormant: "bg-slate-100 text-slate-700",
  archived: "bg-slate-100 text-slate-500",
};
