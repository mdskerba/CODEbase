import { render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { useState } from "react";
import TagInput from "./TagInput";

function Harness({ initial = [], max }: { initial?: string[]; max?: number }) {
  const [values, setValues] = useState<string[]>(initial);
  return (
    <TagInput
      id="skills"
      label="Skills"
      values={values}
      onChange={setValues}
      suggestions={["React", "React Native", "Ruby on Rails"]}
      max={max}
    />
  );
}

describe("TagInput", () => {
  it("adds a tag on Enter", async () => {
    render(<Harness />);

    await userEvent.type(screen.getByLabelText(/Skills/), "Rust{Enter}");

    expect(screen.getByText("Rust")).toBeInTheDocument();
  });

  it("adds a tag on comma, which is how people actually type lists", async () => {
    render(<Harness />);

    await userEvent.type(screen.getByLabelText(/Skills/), "Rust,");

    expect(screen.getByText("Rust")).toBeInTheDocument();
  });

  // The server dedupes too, but doing it here avoids a confusing round trip
  // where the tag you just typed silently fails to appear.
  it("refuses a duplicate regardless of case", async () => {
    render(<Harness initial={["React"]} />);

    await userEvent.type(screen.getByLabelText(/Skills/), "react{Enter}");

    expect(screen.getAllByText(/^React$/)).toHaveLength(1);
  });

  it("removes a tag with its remove button", async () => {
    render(<Harness initial={["React", "Rust"]} />);

    await userEvent.click(screen.getByRole("button", { name: "Remove React" }));

    expect(screen.queryByText("React")).not.toBeInTheDocument();
    expect(screen.getByText("Rust")).toBeInTheDocument();
  });

  it("removes the last tag on Backspace in an empty field", async () => {
    render(<Harness initial={["React", "Rust"]} />);

    await userEvent.type(screen.getByLabelText(/Skills/), "{Backspace}");

    expect(screen.queryByText("Rust")).not.toBeInTheDocument();
  });

  // P0-2 caps can_help_with at five entries, and the model enforces it. The UI
  // has to make that visible rather than letting someone type a sixth and lose it.
  it("stops at the limit and says so", async () => {
    render(<Harness initial={["a", "b"]} max={2} />);

    const input = screen.getByLabelText(/Skills/);
    expect(input).toBeDisabled();
    expect(screen.getByPlaceholderText("Limit of 2 reached")).toBeInTheDocument();
    expect(screen.getByText("2 of 2")).toBeInTheDocument();
  });

  it("suggests from the curated vocabulary once you have typed enough", async () => {
    render(<Harness />);

    await userEvent.type(screen.getByLabelText(/Skills/), "rea");

    expect(screen.getByRole("button", { name: "+ React" })).toBeInTheDocument();
    expect(screen.getByRole("button", { name: "+ React Native" })).toBeInTheDocument();
  });

  it("does not suggest something already chosen", async () => {
    render(<Harness initial={["React"]} />);

    await userEvent.type(screen.getByLabelText(/Skills/), "rea");

    expect(screen.queryByRole("button", { name: "+ React" })).not.toBeInTheDocument();
    expect(screen.getByRole("button", { name: "+ React Native" })).toBeInTheDocument();
  });
});
