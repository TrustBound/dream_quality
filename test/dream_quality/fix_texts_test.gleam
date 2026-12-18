//// Fixes of files that are not Gleam modules. A safe fix of Markdown is
//// made only outside its code, a safe fix of `gleam.toml` never, and an
//// unsafe fix of a text is made with `--unsafe`.

import dream_quality.{Safe, Unsafe}
import dream_test/matchers.{be_equal, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/commands.{
  GuideContentsRule, RootedStandards, SectionOrderRule, TextFile, TextOneToTwo,
  run_in_vm,
}
import fixtures/fix_packages.{create_fix_package}
import simplifile.{read}

const shop_source = "pub fn get_total() -> Int {\n  0\n}\n"

const toml = "name = \"shop\"\nversion = \"1.0.0\"\n"

pub fn tests() -> TestSuite {
  describe("fix of a text file", [
    it("makes a safe fix of Markdown text outside the code", fn() {
      // Arrange
      let guide = "# Guide\n\nStep 1.\n\n```gleam\nlet x = 0\n```\n"
      let root =
        create_fix_package(name: "text-md-safe", files: [
          #("src/shop.gleam", shop_source),
          #("docs/guide.md", guide),
        ])
      let standards =
        RootedStandards(
          rules: [TextOneToTwo(paths: ["docs/*.md"], safety: Safe)],
          root:,
        )

      // Act
      let _ = run_in_vm(arguments: ["fix", "--allow-uncommitted"], standards:)

      // Assert
      read(root <> "/docs/guide.md")
      |> should
      |> be_equal(Ok("# Guide\n\nStep 2.\n\n```gleam\nlet x = 0\n```\n"))
      |> or_fail_with("Expected the 1 of the text to become 2")
    }),
    it("writes the list of contents of a guide after its proofs", fn() {
      // Arrange
      let guide = "# Guide\n\n```gleam\nlet x = 1\n```\n\n## Install\n"
      let root =
        create_fix_package(name: "text-contents", files: [
          #("src/shop.gleam", shop_source),
          #("docs/guide.md", guide),
        ])
      let standards =
        RootedStandards(rules: [GuideContentsRule(["docs/*.md"])], root:)

      // Act
      let outcome =
        run_in_vm(arguments: ["fix", "--allow-uncommitted"], standards:)

      // Assert
      #(outcome.exit_code, read(root <> "/docs/guide.md"))
      |> should
      |> be_equal(#(
        0,
        Ok(
          "# Guide\n\n```gleam\nlet x = 1\n```\n\n## Contents\n\n- [Install](#install)\n\n## Install\n",
        ),
      ))
      |> or_fail_with("Expected the list, and the fence as it was")
    }),
    it("moves a section of the README with its code after its proofs", fn() {
      // Arrange
      let readme =
        "# Shop\n\n## Install\n\n```sh\ngleam add shop\n```\n\n## Features\n\nFast.\n"
      let root =
        create_fix_package(name: "text-order", files: [
          #("src/shop.gleam", shop_source),
          #("README.md", readme),
        ])
      let standards =
        RootedStandards(
          rules: [SectionOrderRule(["Features", "Install"])],
          root:,
        )

      // Act
      let outcome =
        run_in_vm(arguments: ["fix", "--allow-uncommitted"], standards:)

      // Assert
      #(outcome.exit_code, read(root <> "/README.md"))
      |> should
      |> be_equal(#(
        0,
        Ok(
          "# Shop\n\n## Features\n\nFast.\n\n## Install\n\n```sh\ngleam add shop\n```\n",
        ),
      ))
      |> or_fail_with("Expected Features first, with the fence as it was")
    }),
    it("refuses a safe fix of the code in a Markdown fence", fn() {
      // Arrange
      let guide = "# Guide\n\n```gleam\nlet x = 1\n```\n"
      let root =
        create_fix_package(name: "text-md-fence", files: [
          #("src/shop.gleam", shop_source),
          #("docs/guide.md", guide),
        ])
      let standards =
        RootedStandards(
          rules: [TextOneToTwo(paths: ["docs/*.md"], safety: Safe)],
          root:,
        )

      // Act
      let outcome =
        run_in_vm(arguments: ["fix", "--allow-uncommitted"], standards:)

      // Assert
      #(outcome.exit_code, outcome.output, read(root <> "/docs/guide.md"))
      |> should
      |> be_equal(#(
        2,
        "fix wrote nothing: a safe fix changes code, HTML or a comment in docs/guide.md. A safe fix of Markdown changes only the text outside them",
        Ok(guide),
      ))
      |> or_fail_with("Expected the fence to stay as it was")
    }),
    it("refuses a safe fix of indented code and of an HTML comment", fn() {
      // Arrange
      let indented = "# Guide\n\n    let x = 1\n"
      let comment = "# Notes\n\n<!-- 1 -->\n"
      let root =
        create_fix_package(name: "text-md-other", files: [
          #("src/shop.gleam", shop_source),
          #("docs/indented.md", indented),
          #("docs/comment.md", comment),
        ])
      let standards =
        RootedStandards(
          rules: [TextOneToTwo(paths: ["docs/*.md"], safety: Safe)],
          root:,
        )

      // Act
      let _ = run_in_vm(arguments: ["fix", "--allow-uncommitted"], standards:)

      // Assert
      #(read(root <> "/docs/indented.md"), read(root <> "/docs/comment.md"))
      |> should
      |> be_equal(#(Ok(indented), Ok(comment)))
      |> or_fail_with("Expected the code and the comment to stay as they were")
    }),
    it("refuses a safe fix of gleam.toml", fn() {
      // Arrange
      let root =
        create_fix_package(name: "text-toml-safe", files: [
          #("src/shop.gleam", shop_source),
        ])
      let standards =
        RootedStandards(
          rules: [TextOneToTwo(paths: ["gleam.toml"], safety: Safe)],
          root:,
        )

      // Act
      let outcome =
        run_in_vm(arguments: ["fix", "--allow-uncommitted"], standards:)

      // Assert
      #(outcome.exit_code, outcome.output, read(root <> "/gleam.toml"))
      |> should
      |> be_equal(#(
        2,
        "fix wrote nothing: a safe fix changes gleam.toml, which sets how the package builds, so the fix must be unsafe",
        Ok(toml),
      ))
      |> or_fail_with("Expected gleam.toml to stay as it was")
    }),
    it("makes an unsafe fix of gleam.toml with --unsafe", fn() {
      // Arrange
      let root =
        create_fix_package(name: "text-toml-unsafe", files: [
          #("src/shop.gleam", shop_source),
        ])
      let standards =
        RootedStandards(
          rules: [
            TextOneToTwo(
              paths: ["gleam.toml"],
              safety: Unsafe(because: "the version changes"),
            ),
          ],
          root:,
        )

      // Act
      let _ =
        run_in_vm(
          arguments: ["fix", "--unsafe", "--allow-uncommitted"],
          standards:,
        )

      // Assert
      read(root <> "/gleam.toml")
      |> should
      |> be_equal(Ok("name = \"shop\"\nversion = \"2.0.0\"\n"))
      |> or_fail_with("Expected the unsafe fix of the version")
    }),
    it("refuses a safe fix of a text that is not Markdown", fn() {
      // Arrange
      let root =
        create_fix_package(name: "text-other-safe", files: [
          #("src/shop.gleam", shop_source),
          #("notes.txt", "1"),
        ])
      let standards =
        RootedStandards(
          rules: [TextOneToTwo(paths: ["notes.txt"], safety: Safe)],
          root:,
        )

      // Act
      let outcome =
        run_in_vm(arguments: ["fix", "--allow-uncommitted"], standards:)

      // Assert
      #(outcome.output, read(root <> "/notes.txt"))
      |> should
      |> be_equal(#(
        "fix wrote nothing: a safe fix changes notes.txt. The tool can prove a safe fix of a Gleam module or of Markdown only, so the fix must be unsafe",
        Ok("1"),
      ))
      |> or_fail_with("Expected the text to stay as it was")
    }),
    it("makes an unsafe fix that a module rule gives for a text file", fn() {
      // Arrange
      let root =
        create_fix_package(name: "text-file", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  0\n}\n"),
          #("src/shop/price.gleam", "pub fn get_price() -> Int {\n  1\n}\n"),
          #("README.md", "1"),
        ])
      let standards = RootedStandards(rules: [TextFile], root:)

      // Act
      let outcome =
        run_in_vm(
          arguments: ["fix", "--unsafe", "--allow-uncommitted"],
          standards:,
        )

      // Assert
      #(outcome.output, read(root <> "/README.md"))
      |> should
      |> be_equal(#(
        "fix wrote nothing: a fix of Fix.TextFile in src/shop.gleam did not remove its problem",
        Ok("1"),
      ))
      |> or_fail_with("Expected the proof that the fix removes its problem")
    }),
  ])
}
