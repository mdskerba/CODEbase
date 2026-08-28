import { render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import VisibilityToggle, { type VisibilityLevel } from "./VisibilityToggle";

describe("VisibilityToggle", () => {
  it("offers exactly the three levels the model accepts", () => {
    render(<VisibilityToggle field="bio" value="all_members" onChange={() => {}} />);

    expect(screen.getAllByRole("radio")).toHaveLength(3);
    expect(screen.getByRole("radio", { name: "All members" })).toBeInTheDocument();
    expect(screen.getByRole("radio", { name: "Alumni only" })).toBeInTheDocument();
    expect(screen.getByRole("radio", { name: "Hidden" })).toBeInTheDocument();
  });

  it("marks the current level as checked, so screen readers announce it", () => {
    render(<VisibilityToggle field="bio" value="hidden" onChange={() => {}} />);

    expect(screen.getByRole("radio", { name: "Hidden" })).toBeChecked();
    expect(screen.getByRole("radio", { name: "All members" })).not.toBeChecked();
  });

  it("reports the level that was chosen", async () => {
    const chosen: VisibilityLevel[] = [];
    render(
      <VisibilityToggle field="bio" value="all_members" onChange={(l) => chosen.push(l)} />,
    );

    await userEvent.click(screen.getByRole("radio", { name: "Hidden" }));

    expect(chosen).toEqual(["hidden"]);
  });
});
