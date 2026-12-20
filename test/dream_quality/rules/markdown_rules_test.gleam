//// The rules of Markdown files and of the files of a package: each rule
//// runs on samples of a README, a guide or a release note.

import dream_quality/rules/docs.{
  fence_language, guide_contents, guide_example, link_target, link_text,
  readme_extra_section, readme_missing_section, readme_section_order,
  release_note_missing_section,
}
import dream_quality/rules/modules.{necessary_files}
import dream_quality/sample.{
  add_file, create_expected_file_problem, create_expected_problem, create_sample,
  run_rule,
}
import dream_test/matchers.{or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, group, it}
import matchers/have_problems.{have_problems}

pub fn tests() -> TestSuite {
  describe("the rules of Markdown and of files", [
    group("Docs.FenceLanguage", [
      it("reports a fence that names no language", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "README.md",
            source: "# Shop\n```\nlet a = 1\n```\n",
          )

        // Act
        let problems = run_rule(sample, fence_language())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "```\nlet a = 1",
            message: "this code fence names no language: write it after the opening fence, such as gleam, or text illustration for a drawing",
          ),
        ])
        |> or_fail_with("Expected the problems of the rule")
      }),
      it("passes a fence that names its language", fn() {
        // Arrange
        let sample =
          create_sample(path: "README.md", source: "```gleam\nlet a = 1\n```\n")

        // Act
        let problems = run_rule(sample, fence_language())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the problems of the rule")
      }),
      it("passes an unnamed fence inside a longer fence", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "README.md",
            source: "````md\n```\nx\n```\n````\n",
          )

        // Act
        let problems = run_rule(sample, fence_language())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the problems of the rule")
      }),
      it("reports a fence in a guide in a folder", fn() {
        // Arrange
        let sample =
          create_sample(path: "docs/guides/start.md", source: "~~~\nx\n~~~\n")

        // Act
        let problems = run_rule(sample, fence_language())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "~~~\nx",
            message: "this code fence names no language: write it after the opening fence, such as gleam, or text illustration for a drawing",
          ),
        ])
        |> or_fail_with("Expected the problems of the rule")
      }),
    ]),
    group("Docs.ReadmeMissingSection", [
      it("passes a README with each section", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "README.md",
            source: "## What is Shop?\n## Features\n## Installation\n",
          )

        // Act
        let problems =
          run_rule(
            sample,
            readme_missing_section(["What is *?", "Features", "Installation"]),
          )

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the problems of the rule")
      }),
      it("reports a missing section as a problem of the whole file", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "README.md",
            source: "## What is Shop?\n## Features\n",
          )

        // Act
        let problems =
          run_rule(
            sample,
            readme_missing_section(["What is *?", "Features", "Installation"]),
          )

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_file_problem(
            path: "README.md",
            message: "no ## heading is \"Installation\": add the section",
          ),
        ])
        |> or_fail_with("Expected the problems of the rule")
      }),
      it("does not match a heading that the star does not fit", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "README.md",
            source: "## What Shop is\n## Features\n## Installation\n",
          )

        // Act
        let problems =
          run_rule(
            sample,
            readme_missing_section(["What is *?", "Features", "Installation"]),
          )

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_file_problem(
            path: "README.md",
            message: "no ## heading is \"What is *?\": add the section",
          ),
        ])
        |> or_fail_with("Expected the problems of the rule")
      }),
      it("does not take a group heading as the section", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "README.md",
            source: "## What is Shop?\n### Features\n## Installation\n",
          )

        // Act
        let problems =
          run_rule(
            sample,
            readme_missing_section(["What is *?", "Features", "Installation"]),
          )

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_file_problem(
            path: "README.md",
            message: "no ## heading is \"Features\": add the section",
          ),
        ])
        |> or_fail_with("Expected the problems of the rule")
      }),
      it("does not take a heading in a fence as the section", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "README.md",
            source: "## What is Shop?\n## Installation\n```md\n## Features\n```\n",
          )

        // Act
        let problems =
          run_rule(
            sample,
            readme_missing_section(["What is *?", "Features", "Installation"]),
          )

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_file_problem(
            path: "README.md",
            message: "no ## heading is \"Features\": add the section",
          ),
        ])
        |> or_fail_with("Expected the problems of the rule")
      }),
      it("matches a name with two stars", fn() {
        // Arrange
        let sample =
          create_sample(path: "README.md", source: "## What is Shop for you?\n")

        // Act
        let problems =
          run_rule(sample, readme_missing_section(["What is * for *?"]))

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the problems of the rule")
      }),
      it(
        "does not match a name with two stars when a middle part is missing",
        fn() {
          // Arrange
          let sample =
            create_sample(path: "README.md", source: "## What is Shop?\n")

          // Act
          let problems =
            run_rule(sample, readme_missing_section(["What is * for *?"]))

          // Assert
          problems
          |> should
          |> have_problems([
            create_expected_file_problem(
              path: "README.md",
              message: "no ## heading is \"What is * for *?\": add the section",
            ),
          ])
          |> or_fail_with("Expected the problems of the rule")
        },
      ),
    ]),
    group("Docs.ReadmeExtraSection", [
      it("reports a section that is not on the list", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "README.md",
            source: "## What is Shop?\n## Roadmap\n",
          )

        // Act
        let problems =
          run_rule(
            sample,
            readme_extra_section(["What is *?", "Features", "Installation"]),
          )

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "## Roadmap",
            message: "## Roadmap is not a section of the list: make it a ### group of a section of the list, or remove it",
          ),
        ])
        |> or_fail_with("Expected the problems of the rule")
      }),
      it("passes a group under a section of the list", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "README.md",
            source: "## Features\n### Fast carts\n",
          )

        // Act
        let problems =
          run_rule(
            sample,
            readme_extra_section(["What is *?", "Features", "Installation"]),
          )

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the problems of the rule")
      }),
    ]),
    group("Docs.ReadmeSectionOrder", [
      it("reports a section before one that the list puts first", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "README.md",
            source: "## What is Shop?\n## Installation\n## Features\n",
          )

        // Act
        let problems =
          run_rule(
            sample,
            readme_section_order(["What is *?", "Features", "Installation"]),
          )

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "## Installation",
            message: "## Installation comes before ## Features, which the list puts first: move it after ## Features",
          ),
        ])
        |> or_fail_with("Expected the problems of the rule")
      }),
      it("passes the sections in order with another heading between", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "README.md",
            source: "## What is Shop?\n## Roadmap\n## Features\n## Installation\n",
          )

        // Act
        let problems =
          run_rule(
            sample,
            readme_section_order(["What is *?", "Features", "Installation"]),
          )

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the problems of the rule")
      }),
      it("reports only the section that comes too early", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "README.md",
            source: "## Installation\n## What is Shop?\n## Features\n",
          )

        // Act
        let problems =
          run_rule(
            sample,
            readme_section_order(["What is *?", "Features", "Installation"]),
          )

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "## Installation",
            message: "## Installation comes before ## What is Shop?, which the list puts first: move it after ## What is Shop?",
          ),
        ])
        |> or_fail_with("Expected the problems of the rule")
      }),
    ]),
    group("Docs.ReleaseNoteMissingSection", [
      it("reports a missing section of a release note", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "releases/release-1.0.0.md",
            source: "## Key Highlights\n",
          )

        // Act
        let problems =
          run_rule(
            sample,
            release_note_missing_section(["Key Highlights", "Upgrading"]),
          )

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_file_problem(
            path: "releases/release-1.0.0.md",
            message: "no ## heading is \"Upgrading\": add the section",
          ),
        ])
        |> or_fail_with("Expected the problems of the rule")
      }),
      it("passes a release note with each section of the list", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "releases/release-1.0.0.md",
            source: "## Key Highlights\n## Testing\n## Upgrading\n",
          )

        // Act
        let problems =
          run_rule(
            sample,
            release_note_missing_section(["Key Highlights", "Upgrading"]),
          )

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the problems of the rule")
      }),
    ]),
    group("Docs.LinkText", [
      it("reports a link text on the list in any case", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "README.md",
            source: "Read the guide: [Click here](docs/start.md).\n",
          )

        // Act
        let problems = run_rule(sample, link_text(["click here"]))

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "Read the guide",
            message: "the text of this link is \"Click here\", which does not name its target: write words that describe the target",
          ),
        ])
        |> or_fail_with("Expected the problems of the rule")
      }),
      it("passes a link text that only holds a text of the list", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "README.md",
            source: "[click here for the guide](docs/start.md)\n",
          )

        // Act
        let problems = run_rule(sample, link_text(["click here"]))

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the problems of the rule")
      }),
      it("passes an image with a text of the list", fn() {
        // Arrange
        let sample =
          create_sample(path: "README.md", source: "![click here](logo.png)\n")

        // Act
        let problems = run_rule(sample, link_text(["click here"]))

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the problems of the rule")
      }),
    ]),
    group("Docs.LinkTarget", [
      it("reports a link to a file that the package does not have", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "README.md",
            source: "Read [the guide](docs/guide.md).\n",
          )

        // Act
        let problems = run_rule(sample, link_target())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "Read [the guide]",
            message: "docs/guide.md is not a file of the package: correct the link, or add the file",
          ),
        ])
        |> or_fail_with("Expected the problems of the rule")
      }),
      it("passes a link to a file of the package", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "README.md",
            source: "Read [the guide](docs/guide.md).\n",
          )
          |> add_file(path: "docs/guide.md", source: "# Guide\n")

        // Act
        let problems = run_rule(sample, link_target())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the problems of the rule")
      }),
      it("reads a link from the folder of its file", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "docs/guides/start.md",
            source: "Back to [the README](../../README.md).\n",
          )
          |> add_file(path: "README.md", source: "# Shop\n")

        // Act
        let problems = run_rule(sample, link_target())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the problems of the rule")
      }),
      it("passes web addresses, headings, pages and mail", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "README.md",
            source: "[a](https://example.com/x.md) [b](#install) [c](api.html) [d](mailto:shop@example.com)\n",
          )

        // Act
        let problems = run_rule(sample, link_target())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the problems of the rule")
      }),
      it("passes a link above the root", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "README.md",
            source: "[other](../other/README.md)\n",
          )

        // Act
        let problems = run_rule(sample, link_target())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the problems of the rule")
      }),
      it("passes a link to a folder that holds a file", fn() {
        // Arrange
        let sample =
          create_sample(path: "README.md", source: "[guides](docs/guides/)\n")
          |> add_file(path: "docs/guides/start.md", source: "# Start\n")

        // Act
        let problems = run_rule(sample, link_target())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the problems of the rule")
      }),
      it("reports an image that the package does not have", fn() {
        // Arrange
        let sample =
          create_sample(path: "README.md", source: "![logo](images/logo.png)\n")

        // Act
        let problems = run_rule(sample, link_target())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "![logo]",
            message: "images/logo.png is not a file of the package: correct the link, or add the file",
          ),
        ])
        |> or_fail_with("Expected the problems of the rule")
      }),
      it("reports the file of a link to a heading", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "README.md",
            source: "[install](docs/guide.md#install)\n",
          )

        // Act
        let problems = run_rule(sample, link_target())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "[install]",
            message: "docs/guide.md is not a file of the package: correct the link, or add the file",
          ),
        ])
        |> or_fail_with("Expected the problems of the rule")
      }),
      it("passes a link in a line with an indent of four", fn() {
        // Arrange
        let sample =
          create_sample(path: "README.md", source: "    [a](missing.md)\n")

        // Act
        let problems = run_rule(sample, link_target())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the problems of the rule")
      }),
      it("passes a link in a code fence", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "README.md",
            source: "```md\n[a](missing.md)\n```\n",
          )

        // Act
        let problems = run_rule(sample, link_target())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the problems of the rule")
      }),
      it("passes a link with a percent sign", fn() {
        // Arrange
        let sample =
          create_sample(path: "README.md", source: "[a](my%20guide.md)\n")

        // Act
        let problems = run_rule(sample, link_target())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the problems of the rule")
      }),
    ]),
    group("Files.NecessaryFiles", [
      it("reports a missing file as a problem of the whole file", fn() {
        // Arrange
        let sample = create_sample(path: "README.md", source: "# Shop\n")

        // Act
        let problems =
          run_rule(sample, necessary_files(["README.md", "LICENSE"]))

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_file_problem(
            path: "LICENSE",
            message: "LICENSE is not in the package: add it",
          ),
        ])
        |> or_fail_with("Expected the problems of the rule")
      }),
      it("passes the files that the package has", fn() {
        // Arrange
        let sample =
          create_sample(path: "README.md", source: "# Shop\n")
          |> add_file(path: "LICENSE", source: "MIT\n")

        // Act
        let problems =
          run_rule(sample, necessary_files(["README.md", "LICENSE"]))

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the problems of the rule")
      }),
      it("reports a folder that holds no file", fn() {
        // Arrange
        let sample = create_sample(path: "README.md", source: "# Shop\n")

        // Act
        let problems = run_rule(sample, necessary_files(["docs/guides/"]))

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_file_problem(
            path: "docs/guides",
            message: "docs/guides/ is not in the package: add it",
          ),
        ])
        |> or_fail_with("Expected the problems of the rule")
      }),
      it(
        "does not take a file that starts with the folder name as the folder",
        fn() {
          // Arrange
          let sample =
            create_sample(path: "README.md", source: "# Shop\n")
            |> add_file(path: "docs/guides.md", source: "# Guides\n")

          // Act
          let problems = run_rule(sample, necessary_files(["docs/guides/"]))

          // Assert
          problems
          |> should
          |> have_problems([
            create_expected_file_problem(
              path: "docs/guides",
              message: "docs/guides/ is not in the package: add it",
            ),
          ])
          |> or_fail_with("Expected the problems of the rule")
        },
      ),
      it("passes a pattern that matches a file", fn() {
        // Arrange
        let sample =
          create_sample(path: "README.md", source: "# Shop\n")
          |> add_file(path: "releases/release-1.0.0.md", source: "# 1.0.0\n")

        // Act
        let problems =
          run_rule(sample, necessary_files(["releases/release-*.md"]))

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the problems of the rule")
      }),
      it("reports a pattern that matches no file", fn() {
        // Arrange
        let sample = create_sample(path: "README.md", source: "# Shop\n")

        // Act
        let problems =
          run_rule(sample, necessary_files(["releases/release-*.md"]))

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_file_problem(
            path: "releases/release-*.md",
            message: "releases/release-*.md is not in the package: add it",
          ),
        ])
        |> or_fail_with("Expected the problems of the rule")
      }),
    ]),
    group("Docs.GuideExample", [
      it("reports a guide with only a text block", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "docs/guides/cart.md",
            source: "# Cart\n```text\ncart\n```\n",
          )

        // Act
        let problems = run_rule(sample, guide_example(["docs/guides/*.md"]))

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_file_problem(
            path: "docs/guides/cart.md",
            message: "this guide has no gleam code fence: show the code of the task in a gleam block",
          ),
        ])
        |> or_fail_with("Expected the problems of the rule")
      }),
      it("passes a guide with a gleam block", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "docs/guides/cart.md",
            source: "# Cart\n```gleam\nlet a = 1\n```\n",
          )

        // Act
        let problems = run_rule(sample, guide_example(["docs/guides/*.md"]))

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the problems of the rule")
      }),
      it("reports a guide whose gleam block is inside another fence", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "docs/guides/cart.md",
            source: "````md\n```gleam\nlet a = 1\n```\n````\n",
          )

        // Act
        let problems = run_rule(sample, guide_example(["docs/guides/*.md"]))

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_file_problem(
            path: "docs/guides/cart.md",
            message: "this guide has no gleam code fence: show the code of the task in a gleam block",
          ),
        ])
        |> or_fail_with("Expected the problems of the rule")
      }),
    ]),
    group("Docs.GuideContents", [
      it("reports a guide with no link to a heading", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "docs/guides/cart.md",
            source: "# Cart\n[shop](../shop.md)\n",
          )

        // Act
        let problems = run_rule(sample, guide_contents(["docs/guides/*.md"]))

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_file_problem(
            path: "docs/guides/cart.md",
            message: "this guide has no link to one of its own headings: add a list of contents with links to its sections",
          ),
        ])
        |> or_fail_with("Expected the problems of the rule")
      }),
      it("passes a guide with a link to one of its headings", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "docs/guides/cart.md",
            source: "# Cart\n- [Install](#install)\n## Install\n",
          )

        // Act
        let problems = run_rule(sample, guide_contents(["docs/guides/*.md"]))

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the problems of the rule")
      }),
      it("reports a guide whose heading link is in a code fence", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "docs/guides/cart.md",
            source: "```md\n[Install](#install)\n```\n",
          )

        // Act
        let problems = run_rule(sample, guide_contents(["docs/guides/*.md"]))

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_file_problem(
            path: "docs/guides/cart.md",
            message: "this guide has no link to one of its own headings: add a list of contents with links to its sections",
          ),
        ])
        |> or_fail_with("Expected the problems of the rule")
      }),
      it("reports a guide that links to a heading of another file", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "docs/guides/cart.md",
            source: "[Install](start.md#install)\n",
          )

        // Act
        let problems = run_rule(sample, guide_contents(["docs/guides/*.md"]))

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_file_problem(
            path: "docs/guides/cart.md",
            message: "this guide has no link to one of its own headings: add a list of contents with links to its sections",
          ),
        ])
        |> or_fail_with("Expected the problems of the rule")
      }),
    ]),
    group("correct Markdown in each form of CommonMark", [
      it("passes a README whose sections are underlined headings", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "README.md",
            source: "What is Shop?\n-------------\n\nFeatures\n--------\n\nInstallation\n---\n\n## License\n",
          )

        // Act
        let problems =
          run_rule(
            sample,
            readme_missing_section([
              "What is *?",
              "Features",
              "Installation",
              "License",
            ]),
          )

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the problems of the rule")
      }),
      it("passes a release note whose section is underlined with dashes", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "releases/v1.md",
            source: "# v1\n\nKey Highlights\n---\n\ntext\n",
          )

        // Act
        let problems =
          run_rule(sample, release_note_missing_section(["Key Highlights"]))

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the problems of the rule")
      }),
      it("does not read a line of dashes after a blank line as a heading", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "README.md",
            source: "## What is Shop?\n## Features\n## Installation\n## License\n\nTrial\n\n---\n",
          )

        // Act
        let problems =
          run_rule(
            sample,
            readme_extra_section([
              "What is *?",
              "Features",
              "Installation",
              "License",
            ]),
          )

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the problems of the rule")
      }),
      it(
        "does not read a line of equal signs in a list as a heading of the README",
        fn() {
          // Arrange
          let sample =
            create_sample(
              path: "README.md",
              source: "## What is Shop?\n## Features\n## Installation\n## License\n\n- Extra\n===\n",
            )

          // Act
          let problems =
            run_rule(
              sample,
              readme_extra_section([
                "What is *?",
                "Features",
                "Installation",
                "License",
              ]),
            )

          // Assert
          problems
          |> should
          |> have_problems([])
          |> or_fail_with("Expected the problems of the rule")
        },
      ),
      it("passes a section whose heading has a badge", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "README.md",
            source: "## What is Shop?\n## Features\n## Installation\n## License <a href=\"x\"><img alt=\"t\" src=\"y\"></a>\n",
          )

        // Act
        let problems =
          run_rule(
            sample,
            readme_missing_section([
              "What is *?",
              "Features",
              "Installation",
              "License",
            ]),
          )

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the problems of the rule")
      }),
      it("does not report a heading with a badge as an extra section", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "README.md",
            source: "## What is Shop?\n## Features\n## Installation\n## License <a href=\"x\"><img alt=\"t\" src=\"y\"></a>\n",
          )

        // Act
        let problems =
          run_rule(
            sample,
            readme_extra_section([
              "What is *?",
              "Features",
              "Installation",
              "License",
            ]),
          )

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the problems of the rule")
      }),
      it("passes a section whose heading has emphasis and code", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "README.md",
            source: "## What is **Shop**?\n## `Features`\n## _Installation_\n## License ![badge](b.svg)\n",
          )

        // Act
        let problems =
          run_rule(
            sample,
            readme_missing_section([
              "What is *?",
              "Features",
              "Installation",
              "License",
            ]),
          )

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the problems of the rule")
      }),
      it("reads no link inside a pre block", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "README.md",
            source: "<pre>\n## in html\n[h](nope10.md)\n</pre>\n",
          )

        // Act
        let problems = run_rule(sample, link_target())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the problems of the rule")
      }),
      it("reads no heading inside a pre block", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "README.md",
            source: "## What is Shop?\n## Features\n## Installation\n## License\n\n<pre>\n## in html\n</pre>\n",
          )

        // Act
        let problems =
          run_rule(
            sample,
            readme_extra_section([
              "What is *?",
              "Features",
              "Installation",
              "License",
            ]),
          )

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the problems of the rule")
      }),
      it("reads no link in a details block before its blank line", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "README.md",
            source: "<details>\n[y](gone10.md)\n</details>\n",
          )

        // Act
        let problems = run_rule(sample, link_target())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the problems of the rule")
      }),
      it("reads a link in a details block after its blank line", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "README.md",
            source: "<details>\n\n[y](gone10.md)\n\n</details>\n",
          )

        // Act
        let problems = run_rule(sample, link_target())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "[y](gone10.md)",
            message: "gone10.md is not a file of the package: correct the link, or add the file",
          ),
        ])
        |> or_fail_with("Expected the problems of the rule")
      }),
      it("reads a link after the end of a pre block on its line", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "README.md",
            source: "<pre>\nx\n</pre>\n[y](gone.md)\n",
          )

        // Act
        let problems = run_rule(sample, link_target())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "[y](gone.md)",
            message: "gone.md is not a file of the package: correct the link, or add the file",
          ),
        ])
        |> or_fail_with("Expected the problems of the rule")
      }),
      it("reads no link in a fence in a quote", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "README.md",
            source: "> ```sh\n> [z](nope8.md)\n> ```\n",
          )

        // Act
        let problems = run_rule(sample, link_target())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the problems of the rule")
      }),
      it("passes a guide whose gleam block is in a quote", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "docs/guides/q.md",
            source: "# Q\n\n> ```gleam\n> pub fn a() { 1 }\n> ```\n",
          )

        // Act
        let problems = run_rule(sample, guide_example(["docs/guides/*.md"]))

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the problems of the rule")
      }),
      it("reports a fence in a quote that names no language", fn() {
        // Arrange
        let sample =
          create_sample(path: "README.md", source: "> ```\n> x\n> ```\n")

        // Act
        let problems = run_rule(sample, fence_language())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "> ```\n> x",
            message: "this code fence names no language: write it after the opening fence, such as gleam, or text illustration for a drawing",
          ),
        ])
        |> or_fail_with("Expected the problems of the rule")
      }),
      it(
        "passes a guide whose gleam block is in an ordered list at four spaces",
        fn() {
          // Arrange
          let sample =
            create_sample(
              path: "docs/guides/h.md",
              source: "# H\n\n10. step\n\n    ```gleam\n    pub fn a() { 1 }\n    ```\n",
            )

          // Act
          let problems = run_rule(sample, guide_example(["docs/guides/*.md"]))

          // Assert
          problems
          |> should
          |> have_problems([])
          |> or_fail_with("Expected the problems of the rule")
        },
      ),
      it("passes a guide whose gleam block is in a bullet list", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "docs/guides/g.md",
            source: "# G\n\n- step\n\n  ```gleam\n  pub fn a() { 1 }\n  ```\n",
          )

        // Act
        let problems = run_rule(sample, guide_example(["docs/guides/*.md"]))

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the problems of the rule")
      }),
      it("reports a fence in a list item that names no language", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "README.md",
            source: "- step\n\n  ```\n  x\n  ```\n",
          )

        // Act
        let problems = run_rule(sample, fence_language())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "  ```\n  x",
            message: "this code fence names no language: write it after the opening fence, such as gleam, or text illustration for a drawing",
          ),
        ])
        |> or_fail_with("Expected the problems of the rule")
      }),
      it("reads no link in a fence in a list item", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "README.md",
            source: "- step\n\n  ```sh\n  [x](nope6.md)\n  ```\n",
          )

        // Act
        let problems = run_rule(sample, link_target())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the problems of the rule")
      }),
      it("reads no link in indented code in a list item", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "README.md",
            source: "- step\n\n      [y](nope7.md)\n",
          )

        // Act
        let problems = run_rule(sample, link_target())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the problems of the rule")
      }),
      it("passes a guide with a reference link to its heading", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "docs/guides/w.md",
            source: "# W\n\n[Overview][o]\n\n```gleam\n```\n\n[o]: #w\n",
          )

        // Act
        let problems = run_rule(sample, guide_contents(["docs/guides/*.md"]))

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the problems of the rule")
      }),
      it("passes a guide with an HTML link to its heading", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "docs/guides/p.md",
            source: "# P\n<a href=\"#p\">P</a>\n",
          )

        // Act
        let problems = run_rule(sample, guide_contents(["docs/guides/*.md"]))

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the problems of the rule")
      }),
      it("passes a guide with a link to its heading over two lines", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "docs/guides/m.md",
            source: "# M\n\n[the\nlist](#m)\n",
          )

        // Act
        let problems = run_rule(sample, guide_contents(["docs/guides/*.md"]))

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the problems of the rule")
      }),
      it("reports a guide whose only heading link is in a code span", fn() {
        // Arrange
        let sample =
          create_sample(path: "docs/guides/c.md", source: "# C\n\n`[x](#c)`\n")

        // Act
        let problems = run_rule(sample, guide_contents(["docs/guides/*.md"]))

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_file_problem(
            path: "docs/guides/c.md",
            message: "this guide has no link to one of its own headings: add a list of contents with links to its sections",
          ),
        ])
        |> or_fail_with("Expected the problems of the rule")
      }),
      it("reads no link in a comment that starts in the middle of a line", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "README.md",
            source: "text <!-- a\n[z](gone9.md)\n-->\n",
          )

        // Act
        let problems = run_rule(sample, link_target())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the problems of the rule")
      }),
      it("reads a link after a comment that ends in the middle of a line", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "README.md",
            source: "text <!-- a\nb --> [z](gone9.md)\n",
          )

        // Act
        let problems = run_rule(sample, link_target())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "b --> [z](gone9.md)",
            message: "gone9.md is not a file of the package: correct the link, or add the file",
          ),
        ])
        |> or_fail_with("Expected the problems of the rule")
      }),
      it("passes a guide whose block names Gleam with a capital letter", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "docs/guides/p.md",
            source: "# P\n\n```Gleam\npub fn a() { 1 }\n```\n",
          )

        // Act
        let problems = run_rule(sample, guide_example(["docs/guides/*.md"]))

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the problems of the rule")
      }),
      it(
        "reports a reference link to a file that the package does not have",
        fn() {
          // Arrange
          let sample =
            create_sample(
              path: "README.md",
              source: "Read [the guide][g].\n\n[g]: docs/guide.md\n",
            )

          // Act
          let problems = run_rule(sample, link_target())

          // Assert
          problems
          |> should
          |> have_problems([
            create_expected_problem(
              at: "Read [the guide][g].",
              message: "docs/guide.md is not a file of the package: correct the link, or add the file",
            ),
          ])
          |> or_fail_with("Expected the problems of the rule")
        },
      ),
      it("reports the line where a link over two lines starts", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "README.md",
            source: "Intro.\nRead [the\nguide](docs/guide.md).\n",
          )

        // Act
        let problems = run_rule(sample, link_target())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "Read [the\nguide]",
            message: "docs/guide.md is not a file of the package: correct the link, or add the file",
          ),
        ])
        |> or_fail_with("Expected the problems of the rule")
      }),
      it("reads no link from a reference with no definition", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "README.md",
            source: "Read [the guide][nothing].\n",
          )

        // Act
        let problems = run_rule(sample, link_target())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the problems of the rule")
      }),
      it("does not check the target of an HTML link", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "README.md",
            source: "<a href=\"docs/x.md\">x</a>\n",
          )

        // Act
        let problems = run_rule(sample, link_target())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the problems of the rule")
      }),
      it("reports a missing section whose heading is only in a list item", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "README.md",
            source: "## What is Shop?\n## Features\n## Installation\n\n- step\n\n  ## License\n",
          )

        // Act
        let problems =
          run_rule(
            sample,
            readme_missing_section([
              "What is *?",
              "Features",
              "Installation",
              "License",
            ]),
          )

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_file_problem(
            path: "README.md",
            message: "no ## heading is \"License\": add the section",
          ),
        ])
        |> or_fail_with("Expected the problems of the rule")
      }),
      it("reports a missing section whose heading is only in a quote", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "README.md",
            source: "## What is Shop?\n## Features\n## Installation\n\n> ## License\n",
          )

        // Act
        let problems =
          run_rule(
            sample,
            readme_missing_section([
              "What is *?",
              "Features",
              "Installation",
              "License",
            ]),
          )

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_file_problem(
            path: "README.md",
            message: "no ## heading is \"License\": add the section",
          ),
        ])
        |> or_fail_with("Expected the problems of the rule")
      }),
      it(
        "reports a missing section whose underlined heading is only in a list item",
        fn() {
          // Arrange
          let sample =
            create_sample(
              path: "README.md",
              source: "## What is Shop?\n## Features\n## Installation\n\n- License\n  -------\n",
            )

          // Act
          let problems =
            run_rule(
              sample,
              readme_missing_section([
                "What is *?",
                "Features",
                "Installation",
                "License",
              ]),
            )

          // Assert
          problems
          |> should
          |> have_problems([
            create_expected_file_problem(
              path: "README.md",
              message: "no ## heading is \"License\": add the section",
            ),
          ])
          |> or_fail_with("Expected the problems of the rule")
        },
      ),
      it("does not report a heading in a list item as an extra section", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "README.md",
            source: "## What is Shop?\n## Features\n## Installation\n## License\n\n- step\n\n  ## Extra\n",
          )

        // Act
        let problems =
          run_rule(
            sample,
            readme_extra_section([
              "What is *?",
              "Features",
              "Installation",
              "License",
            ]),
          )

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the problems of the rule")
      }),
      it("does not report a heading in a quote as an extra section", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "README.md",
            source: "## What is Shop?\n## Features\n## Installation\n## License\n\n> ## Extra\n",
          )

        // Act
        let problems =
          run_rule(
            sample,
            readme_extra_section([
              "What is *?",
              "Features",
              "Installation",
              "License",
            ]),
          )

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the problems of the rule")
      }),
      it("does not report the order of a heading in a quote", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "README.md",
            source: "## What is Shop?\n## Features\n## Installation\n## License\n\n> ## Features\n",
          )

        // Act
        let problems =
          run_rule(
            sample,
            readme_section_order([
              "What is *?",
              "Features",
              "Installation",
              "License",
            ]),
          )

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the problems of the rule")
      }),
      it(
        "reports a missing release note section whose heading is only in a quote",
        fn() {
          // Arrange
          let sample =
            create_sample(
              path: "releases/v1.md",
              source: "# v1\n\n> ## Key Highlights\n",
            )

          // Act
          let problems =
            run_rule(sample, release_note_missing_section(["Key Highlights"]))

          // Assert
          problems
          |> should
          |> have_problems([
            create_expected_file_problem(
              path: "releases/v1.md",
              message: "no ## heading is \"Key Highlights\": add the section",
            ),
          ])
          |> or_fail_with("Expected the problems of the rule")
        },
      ),
      it(
        "passes a guide with a gleam block that has options after a comma",
        fn() {
          // Arrange
          let sample =
            create_sample(
              path: "docs/guides/o.md",
              source: "# O\n\n```gleam,ignore\npub fn a() { 1 }\n```\n",
            )

          // Act
          let problems = run_rule(sample, guide_example(["docs/guides/*.md"]))

          // Assert
          problems
          |> should
          |> have_problems([])
          |> or_fail_with("Expected the problems of the rule")
        },
      ),
      it(
        "reports a guide whose block names another language before gleam",
        fn() {
          // Arrange
          let sample =
            create_sample(
              path: "docs/guides/t.md",
              source: "# T\n\n```text,gleam\nx\n```\n",
            )

          // Act
          let problems = run_rule(sample, guide_example(["docs/guides/*.md"]))

          // Assert
          problems
          |> should
          |> have_problems([
            create_expected_file_problem(
              path: "docs/guides/t.md",
              message: "this guide has no gleam code fence: show the code of the task in a gleam block",
            ),
          ])
          |> or_fail_with("Expected the problems of the rule")
        },
      ),
      it("reports a guide whose block language only starts with gleam", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "docs/guides/g.md",
            source: "# G\n\n```gleamish\nx\n```\n",
          )

        // Act
        let problems = run_rule(sample, guide_example(["docs/guides/*.md"]))

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_file_problem(
            path: "docs/guides/g.md",
            message: "this guide has no gleam code fence: show the code of the task in a gleam block",
          ),
        ])
        |> or_fail_with("Expected the problems of the rule")
      }),
    ]),
  ])
}
