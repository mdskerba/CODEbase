export interface InvestorTag {
  slug: string;
  label: string;
}

export interface InvestorAggregateAxis {
  axis: string;
  label: string;
  value: number;
  count: number;
}

/**
 * Present only once the investor has enough published ratings — see
 * InvestorPresenter::MIN_RATINGS_FOR_AGGREGATE. The field is ABSENT rather than
 * zeroed below the threshold, so there is no partial average for a component to
 * render by accident.
 */
export interface InvestorAggregate {
  count: number;
  overall?: number;
  axes?: InvestorAggregateAxis[];
  wouldWorkWithAgain?: { yes: number; of: number };
}

export interface InvestorPayload {
  id: string;
  slug: string;
  name: string;
  kind: string;
  kindLabel: string;
  rateable: boolean;
  oneLiner?: string;
  description?: string;
  website?: string;
  hq?: { city?: string; country?: string };
  stages?: string[];
  stageLabels?: string[];
  chequeRange?: string;
  sectors?: InvestorTag[];
  curated: boolean;
  ratingCount: number;
  aggregate?: InvestorAggregate;
  state: string;
  /**
   * Present only on an entry the viewer themselves suggested. `hidden` covers
   * two opposite outcomes, so the outcome is named rather than inferred.
   */
  review?: {
    outcome: "pending" | "published" | "declined" | "merged";
    note?: string;
    mergedInto?: string;
  };
}

export interface RatingScore {
  axis: string;
  label: string;
  value: number;
}

export interface RatingPayload {
  id: string;
  investorId: string;
  author: { id?: string; name: string; cohort?: string; anonymised: boolean };
  interactionKind: string;
  interactionLabel: string;
  /** Human-readable, e.g. "March 2026". */
  interactionPeriod?: string;
  /** The same date as YYYY-MM, for <input type="month"> when editing. */
  interactionMonth?: string;
  project?: { id: string; title: string };
  scores: RatingScore[];
  overall: number;
  wouldWorkWithAgain?: boolean;
  body?: string;
  state: string;
  isOwn: boolean;
  canEdit: boolean;
  moderationNote?: string;
}

export interface Option {
  value: string;
  label: string;
}

export interface RatingOptions {
  interactionKinds: Option[];
  axes: Option[];
  projects: Option[];
  maxBody: number;
}

export interface InvestorFormOptions {
  kinds: Option[];
  rateableKinds: string[];
  stages: Option[];
  cities: Option[];
  curatedSectors: string[];
}

export const SCORE_MAX = 5;
