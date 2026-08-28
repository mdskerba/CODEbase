import { render, screen } from "@testing-library/react";
import RatingSummary from "./RatingSummary";

/**
 * The server withholds the aggregate below the threshold by omitting the key
 * (see InvestorPresenter). These tests pin the other half of that contract:
 * that the component renders the absence as a statement rather than as a gap,
 * and that it never invents a number from the rating count it does have.
 */
describe("RatingSummary", () => {
  it("shows no score at all when the server withheld the aggregate", () => {
    render(<RatingSummary ratingCount={2} minimum={3} />);

    expect(screen.getByText(/below the 3 needed for an average/)).toBeInTheDocument();
    expect(screen.queryByText(/out of 5/)).not.toBeInTheDocument();
  });

  it("says so plainly when there is nothing at all, rather than showing an empty box", () => {
    render(<RatingSummary ratingCount={0} minimum={3} />);

    expect(screen.getByText("No first-hand accounts yet.")).toBeInTheDocument();
  });

  it("uses the singular for a single account", () => {
    render(<RatingSummary ratingCount={1} minimum={3} />);

    expect(screen.getByText(/1 first-hand account,/)).toBeInTheDocument();
  });

  it("shows the score once the server sends an aggregate", () => {
    render(
      <RatingSummary
        ratingCount={4}
        minimum={3}
        aggregate={{ count: 4, overall: 3.8 }}
      />,
    );

    expect(screen.getByText("3.8")).toBeInTheDocument();
    expect(screen.getByText("4 accounts")).toBeInTheDocument();
  });

  it("renders only the axes the server chose to publish", () => {
    render(
      <RatingSummary
        ratingCount={4}
        minimum={3}
        aggregate={{
          count: 4,
          overall: 4.0,
          axes: [{ axis: "responsiveness", label: "Responsiveness", value: 2.5, count: 4 }],
        }}
      />,
    );

    expect(screen.getByText("Responsiveness")).toBeInTheDocument();
    expect(screen.queryByText("Fairness of terms")).not.toBeInTheDocument();
  });

  it("reports would-work-with-again as a count rather than a percentage", () => {
    render(
      <RatingSummary
        ratingCount={4}
        minimum={3}
        aggregate={{ count: 4, overall: 4.0, wouldWorkWithAgain: { yes: 3, of: 4 } }}
      />,
    );

    expect(screen.getByText("3 of 4")).toBeInTheDocument();
  });
});
