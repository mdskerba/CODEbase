import { render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { vi } from "vitest";
import RatingForm from "./RatingForm";

const post = vi.fn();
const setData = vi.fn();
const transform = vi.fn();

/**
 * useForm is mocked rather than exercised: the interest here is the gate in
 * front of submit, not Inertia's request plumbing. `data` is fed back from the
 * props each render so the component sees the values a real form would.
 */
let data: Record<string, unknown> = {};

vi.mock("@inertiajs/react", () => ({
  useForm: (initial: Record<string, unknown>) => {
    data = { ...initial, ...data };
    return {
      data,
      setData: (key: string, value: unknown) => {
        data = { ...data, [key]: value };
        setData(key, value);
      },
      post,
      patch: vi.fn(),
      transform,
      processing: false,
      errors: {},
    };
  },
}));

const options = {
  interactionKinds: [
    { value: "pitched", label: "Pitched them" },
    { value: "raised", label: "Raised from them" },
  ],
  axes: [{ value: "responsiveness", label: "Responsiveness" }],
  projects: [],
  maxBody: 2000,
};

function renderForm(overrides: Partial<Parameters<typeof RatingForm>[0]> = {}) {
  return render(
    <RatingForm
      investorSlug="cherry-ventures"
      investorName="Cherry Ventures"
      options={options}
      needsConsent={false}
      {...overrides}
    />,
  );
}

describe("RatingForm", () => {
  beforeEach(() => {
    data = {};
    post.mockClear();
    transform.mockClear();
  });

  /*
    A regression. The radio groups use 0 for "not answered", and the first
    version posted those zeroes straight through — where they failed the
    database's 1-5 check and came back as four validation errors on axes the
    member had deliberately left blank.

    It also has to go through `transform` rather than `setData`: setData is a
    React state update that has not landed by the time the request is built, so
    the first submit would send the untranslated values and only a second one
    would be correct.
  */
  describe("unanswered optional scores", () => {
    beforeEach(() => {
      data = {
        investor_rating: {
          interaction_kind: "pitched",
          interaction_at: "2026-03-01",
          overall: 4,
          responsiveness: 2,
          process_clarity: 0,
          terms_fairness: 0,
          helpfulness_after: 0,
          body: "",
        },
      };
    });

    it("are translated at submit time rather than through component state", async () => {
      renderForm();

      await userEvent.click(screen.getByRole("button", { name: "Add my account" }));

      expect(transform).toHaveBeenCalled();
      expect(post).toHaveBeenCalled();
    });

    it("become empty rather than zero, and answered ones are left alone", async () => {
      renderForm();

      await userEvent.click(screen.getByRole("button", { name: "Add my account" }));

      const translate = transform.mock.calls[0]?.[0] as (p: unknown) => {
        investor_rating: Record<string, unknown>;
      };
      const sent = translate(data).investor_rating;

      expect(sent.process_clarity).toBe("");
      expect(sent.terms_fairness).toBe("");
      expect(sent.helpfulness_after).toBe("");
      expect(sent.responsiveness).toBe(2);
      expect(sent.overall).toBe(4);
    });
  });

  /*
    The gate that makes a rating a first-hand account rather than an opinion
    about a stranger — enforced on the server too; this is the half a member
    meets.

    It is deliberately NOT a disabled button. A disabled control is not
    focusable, so a keyboard or screen-reader user could not reach it to find
    out why nothing was happening. Submit stays reachable, refuses, says what is
    missing in a live region, and moves focus to the first offending field.
  */
  describe("an incomplete form", () => {
    it("keeps submit reachable rather than disabling it", () => {
      renderForm();

      expect(screen.getByRole("button", { name: "Add my account" })).toBeEnabled();
    });

    it("refuses to submit and names everything that is missing", async () => {
      renderForm();

      await userEvent.click(screen.getByRole("button", { name: "Add my account" }));

      expect(post).not.toHaveBeenCalled();
      const alert = screen.getByRole("alert");
      expect(alert).toHaveTextContent(/what happened/);
      expect(alert).toHaveTextContent(/when it happened/);
      expect(alert).toHaveTextContent(/an overall score/);
    });

    it("moves focus to the first thing missing, so the fix is one keystroke away", async () => {
      renderForm();

      await userEvent.click(screen.getByRole("button", { name: "Add my account" }));

      expect(document.querySelector("select")).toHaveFocus();
    });

    it("points at the overall score once the interaction is given", async () => {
      data = {
        investor_rating: {
          interaction_kind: "pitched",
          interaction_at: "2026-03-01",
          overall: 0,
          body: "",
        },
      };
      renderForm();

      await userEvent.click(screen.getByRole("button", { name: "Add my account" }));

      expect(post).not.toHaveBeenCalled();
      expect(screen.getByRole("alert")).toHaveTextContent(/an overall score/);
    });

    it("blocks on missing consent, and says so", async () => {
      data = {
        consent: false,
        investor_rating: {
          interaction_kind: "pitched",
          interaction_at: "2026-03-01",
          overall: 4,
          body: "",
        },
      };
      renderForm({ needsConsent: true });

      await userEvent.click(screen.getByRole("button", { name: "Add my account" }));

      expect(post).not.toHaveBeenCalled();
      expect(screen.getByRole("alert")).toHaveTextContent(/your agreement to publish it/);
    });

    // Nothing should shout at somebody who has simply not finished yet.
    it("says nothing until an actual attempt is made", () => {
      renderForm();

      expect(screen.queryByRole("alert")).not.toBeInTheDocument();
    });
  });

  it("submits once everything required is present", async () => {
    data = {
      investor_rating: {
        interaction_kind: "pitched",
        interaction_at: "2026-03-01",
        overall: 4,
        body: "",
      },
    };
    renderForm();

    await userEvent.click(screen.getByRole("button", { name: "Add my account" }));

    expect(post).toHaveBeenCalled();
    expect(screen.queryByRole("alert")).not.toBeInTheDocument();
  });

  // The only mitigation that works for a free-text field, so it has to actually
  // be on the screen.
  it("tells the writer to describe the firm rather than a person", () => {
    renderForm();

    expect(screen.getByText(/Write about the firm, not about a person/)).toBeInTheDocument();
  });

  /*
    A regression. `interaction_at` was hardcoded to "" regardless of what was
    being edited, and since submit is gated on a date being present, the author
    opened the edit form to a blank date and a permanently disabled Save. The
    server was only sending the formatted "July 2024", which an
    <input type="month"> cannot take, so the form could not have prefilled it.
  */
  it("prefills the date when editing, so Save is reachable", () => {
    renderForm({
      existing: {
        id: "r1",
        investorId: "i1",
        author: { name: "Someone", anonymised: false },
        interactionKind: "pitched",
        interactionLabel: "Pitched them",
        interactionPeriod: "July 2024",
        interactionMonth: "2024-07",
        scores: [],
        overall: 3,
        state: "published",
        isOwn: true,
        canEdit: true,
      },
    });

    const month = document.querySelector<HTMLInputElement>('input[type="month"]');

    expect(month?.value).toBe("2024-07");
    expect(screen.getByRole("button", { name: "Save changes" })).toBeEnabled();
  });

  it("collects the date as a month, never a day", () => {
    const { container } = renderForm();

    expect(container.querySelector('input[type="month"]')).toBeInTheDocument();
    expect(container.querySelector('input[type="date"]')).not.toBeInTheDocument();
  });

  // Scores are real radios so they are reachable by keyboard and announced with
  // their value, rather than a row of clickable glyphs.
  it("exposes each score as a labelled radio group", async () => {
    renderForm();

    expect(screen.getByRole("radiogroup", { name: "Overall" })).toBeInTheDocument();
    expect(screen.getByRole("radiogroup", { name: "Responsiveness" })).toBeInTheDocument();

    await userEvent.click(
      screen.getAllByRole("radio", { name: "4" })[0] as HTMLElement,
    );

    expect(setData).toHaveBeenCalled();
  });
});
