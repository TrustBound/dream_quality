//// The safe fix of Docs.ReadmeSectionOrder, attacked with READMEs where
//// moving a section is easy to get wrong.

import dream_quality/rules/docs.{readme_section_order}
import dream_quality/sample.{
  type SampleError, create_sample, get_fixed_source, run_rule,
}
import dream_test/matchers.{be_equal, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import gleam/result.{try}

const path = "README.md"

pub fn tests() -> TestSuite {
  describe("the fix of Docs.ReadmeSectionOrder", [
    it("puts two sections in the order of the list", fn() {
      // Arrange
      let readme =
        "# Shop\n\nIntro.\n\n## Install\n\nRun it.\n\n## Features\n\nFast.\n"

      // Act
      let fixed = fix(readme, ["Features", "Install"])

      // Assert
      fixed
      |> should
      |> be_equal(Ok(
        "# Shop\n\nIntro.\n\n## Features\n\nFast.\n\n## Install\n\nRun it.\n",
      ))
      |> or_fail_with("Expected Features first, and the intro in place")
    }),
    it("keeps a section that the list does not name in its place", fn() {
      // Arrange
      let readme = "# Shop\n\n## B\n\nb\n\n## Extra\n\nx\n\n## A\n\na\n"

      // Act
      let fixed = fix(readme, ["A", "B"])

      // Assert
      fixed
      |> should
      |> be_equal(Ok("# Shop\n\n## A\n\na\n\n## Extra\n\nx\n\n## B\n\nb\n"))
      |> or_fail_with("Expected Extra to stay between the listed places")
    }),
    it("moves a section with its code and its groups", fn() {
      // Arrange
      let readme =
        "# Shop\n\n## Install\n\n```sh\ngleam add shop\n```\n\n### Hex\n\nText.\n\n## Features\n\n- ## Not a section\n\n```markdown\n## Not a section\n```\n"

      // Act
      let fixed = fix(readme, ["Features", "Install"])

      // Assert
      fixed
      |> should
      |> be_equal(Ok(
        "# Shop\n\n## Features\n\n- ## Not a section\n\n```markdown\n## Not a section\n```\n\n## Install\n\n```sh\ngleam add shop\n```\n\n### Hex\n\nText.\n",
      ))
      |> or_fail_with(
        "Expected each section whole, and no split at a heading in code",
      )
    }),
    it("keeps a README with no line end at its end", fn() {
      // Arrange
      let readme = "# Shop\n\n## B\n\nb\n\n## A\n\na"

      // Act
      let fixed = fix(readme, ["A", "B"])

      // Assert
      fixed
      |> should
      |> be_equal(Ok("# Shop\n\n## A\n\na\n\n## B\n\nb"))
      |> or_fail_with(
        "Expected one blank line between, and no line end added at the end",
      )
    }),
    it("keeps the line ends of a README with CRLF", fn() {
      // Arrange
      let readme = "# Shop\r\n\r\n## B\r\n\r\nb\r\n\r\n## A\r\n\r\na"

      // Act
      let fixed = fix(readme, ["A", "B"])

      // Assert
      fixed
      |> should
      |> be_equal(Ok("# Shop\r\n\r\n## A\r\n\r\na\r\n\r\n## B\r\n\r\nb"))
      |> or_fail_with("Expected CRLF in the line that the fix adds")
    }),
    it("keeps the order of two sections that one name matches", fn() {
      // Arrange
      let readme =
        "# Shop\n\n## License\n\nMIT\n\n## What is Shop?\n\none\n\n## What is it?\n\ntwo\n"

      // Act
      let fixed = fix(readme, ["What is *?", "License"])

      // Assert
      fixed
      |> should
      |> be_equal(Ok(
        "# Shop\n\n## What is Shop?\n\none\n\n## What is it?\n\ntwo\n\n## License\n\nMIT\n",
      ))
      |> or_fail_with("Expected the two matched sections in their first order")
    }),
  ])
}

fn fix(readme: String, sections: List(String)) -> Result(String, SampleError) {
  run_rule(create_sample(path:, source: readme), readme_section_order(sections))
  |> try(get_fixed_source(_, path:))
}
