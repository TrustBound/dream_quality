//// What the tool prints when it cannot read or parse a file: the place of
//// the fault and what is wrong, in plain words, never a Gleam value.

import dream_test/matchers.{be_equal, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/golden_files.{read_golden_sarif}
import fixtures/packages.{create_package_with, discard_source}
import matchers/output.{output}
import matchers/run_cli.{run_cli}
import matchers/sarif_value.{sarif_value}

pub fn tests() -> TestSuite {
  describe("failure messages", [
    it("points at the line and column where the source stops parsing", fn() {
      // Arrange: the fault is the brace on line 5.
      let root =
        create_package_with("parse-place", [
          #(
            "src/broken.gleam",
            "pub fn fine() -> Int {\n  1\n}\n\npub fn broken( {\n  1\n}\n",
          ),
        ])

      // Act
      let result =
        [root]
        |> should
        |> run_cli()

      // Assert
      result
      |> output()
      |> be_equal(
        root
        <> "/src/broken.gleam:5:16: could not parse: unexpected token \"{\"\n\nThe run stopped with 1 diagnostic, so it is not complete. No problems.",
      )
      |> or_fail_with("Expected the place of the fault and the token")
    }),
    it("names the end of the file when the source stops too early", fn() {
      // Arrange: the function body never closes.
      let root =
        create_package_with("parse-end", [
          #("src/open.gleam", "pub fn open() -> Int {\n  1\n"),
        ])

      // Act
      let result =
        [root]
        |> should
        |> run_cli()

      // Assert
      result
      |> output()
      |> be_equal(
        root
        <> "/src/open.gleam:3:1: could not parse: unexpected end of file\n\nThe run stopped with 1 diagnostic, so it is not complete. No problems.",
      )
      |> or_fail_with("Expected the end of the file as the place")
    }),
    it("counts the column in characters after text that is not ASCII", fn() {
      // Arrange: "é" is two bytes but one character before the fault.
      let root =
        create_package_with("parse-unicode", [
          #("src/accent.gleam", "const name = \"é\" }\n"),
        ])

      // Act
      let result =
        [root]
        |> should
        |> run_cli()

      // Assert
      result
      |> output()
      |> be_equal(
        root
        <> "/src/accent.gleam:1:18: could not parse: unexpected token \"}\"\n\nThe run stopped with 1 diagnostic, so it is not complete. No problems.",
      )
      |> or_fail_with("Expected the column in characters")
    }),
    it("gives the line and column of a parse fault in SARIF", fn() {
      // Arrange
      let root =
        create_package_with("parse-json", [
          #("src/open.gleam", "pub fn open() -> Int {\n  1\n"),
        ])

      // Act
      let result =
        ["--reporter=sarif", root]
        |> should
        |> run_cli()

      // Assert
      result
      |> output()
      |> sarif_value()
      |> be_equal(read_golden_sarif("parse_place"))
      |> or_fail_with("Expected the log in test/golden/parse_place.sarif")
    }),
    it("gives no location to a diagnostic that has none in SARIF", fn() {
      // Arrange
      let arguments = ["--reporter=sarif", "-x"]

      // Act
      let result =
        arguments
        |> should
        |> run_cli()

      // Assert
      result
      |> output()
      |> sarif_value()
      |> be_equal(read_golden_sarif("no_place"))
      |> or_fail_with("Expected the log in test/golden/no_place.sarif")
    }),
    it("reports a source file it cannot read and lints the others", fn() {
      // Arrange
      let root =
        create_package_with("unreadable-source", [
          #("src/closed.gleam", "pub fn closed() -> Int {\n  1\n}\n"),
          #("src/open.gleam", discard_source),
        ])
      packages.set_no_permissions(root <> "/src/closed.gleam")

      // Act
      let result =
        [root]
        |> should
        |> run_cli()
      packages.set_full_permissions(root <> "/src/closed.gleam")

      // Assert
      result
      |> output()
      |> be_equal(
        root
        <> "/src/closed.gleam: could not read: Permission denied\n\nLint.NoErrorDiscard, 1 error\n"
        <> root
        <> "/src/open.gleam:3:5: [Lint.NoErrorDiscard] This pattern drops the reason. Name it and use it. If there is no reason, write `Error(Nil)`.\n\nThe run stopped with 1 diagnostic, so it is not complete. 1 problem.",
      )
      |> or_fail_with("Expected the read failure and the other file's offense")
    }),
    it("names a missing path once", fn() {
      // Arrange
      let arguments = ["fixtures/cli/missing.gleam"]

      // Act
      let result =
        arguments
        |> should
        |> run_cli()

      // Assert
      result
      |> output()
      |> be_equal(
        "fixtures/cli/missing.gleam: no such file or folder\n\n"
        <> "The run stopped with 1 diagnostic, so it is not complete. No problems.",
      )
      |> or_fail_with("Expected the path once and the plain reason")
    }),
  ])
}
