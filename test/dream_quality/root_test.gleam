//// The root of the standards: with `set_root`, the standards of a project
//// of their own check a package in another folder. Each path of the run is
//// relative to that root.

import dream_quality/internal/cli/command_line.{run_with}
import dream_quality/rules/code.{no_nested_case}
import dream_quality/standards.{
  type Standards, add_rule, create_standards, set_root,
}
import dream_test/matchers.{be_equal, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/packages.{create_package_with, get_current_directory}

pub fn tests() -> TestSuite {
  describe("the root of the standards", [
    it("checks the whole package at the root", fn() {
      // Arrange
      let root = create_root_package("root-whole")

      // Act
      let outcome = run_with([], create_rooted_standards(root))

      // Assert
      outcome.output
      |> should
      |> be_equal(
        "Lint.NoNestedCase, 2 errors\n"
        <> get_nested_line(root <> "/src/grade.gleam")
        <> "\n"
        <> get_nested_line(root <> "/src/other/grade.gleam")
        <> "\n\n2 problems.",
      )
      |> or_fail_with("Expected each file of the package at the root")
    }),
    it("reads a path of the command line from the root", fn() {
      // Arrange
      let root = create_root_package("root-path")

      // Act
      let outcome = run_with(["src/other"], create_rooted_standards(root))

      // Assert
      outcome.output
      |> should
      |> be_equal(
        "Lint.NoNestedCase, 1 error\n"
        <> get_nested_line(root <> "/src/other/grade.gleam")
        <> "\n\n1 problem.",
      )
      |> or_fail_with("Expected the path inside the root")
    }),
    it("keeps a path from the root of the file system as it is", fn() {
      // Arrange
      let root = create_root_package("root-absolute")
      let path = get_current_directory() <> "/" <> root <> "/src/other"

      // Act
      let outcome = run_with([path], create_rooted_standards(root))

      // Assert
      outcome.exit_code
      |> should
      |> be_equal(1)
      |> or_fail_with("Expected the path to find the problem")
    }),
    it("stops when the root holds no gleam.toml", fn() {
      // Arrange
      let root = create_root_package("root-missing")

      // Act
      let outcome = run_with([], create_rooted_standards(root <> "/src"))

      // Assert
      outcome.output
      |> should
      |> be_equal(
        root
        <> "/src: the root of set_root holds no gleam.toml: give the folder of the package, relative to the folder where the command runs",
      )
      |> or_fail_with("Expected the root to be refused")
    }),
    it("says why it finds no package for the root", fn() {
      // Arrange
      let root = "/dream-quality-no-such-folder"

      // Act
      let outcome = run_with([], create_rooted_standards(root))

      // Assert
      outcome.output
      |> should
      |> be_equal(
        "/dream-quality-no-such-folder: no gleam.toml in this folder or in a folder above it",
      )
      |> or_fail_with("Expected the reason of the search")
    }),
    it("says why it finds no package for the root", fn() {
      // Arrange
      let root = "/dream-quality-no-such-folder"

      // Act
      let outcome = run_with([], create_rooted_standards(root))

      // Assert
      outcome.output
      |> should
      |> be_equal(
        "/dream-quality-no-such-folder: no gleam.toml in this folder or in a folder above it",
      )
      |> or_fail_with("Expected the reason of the search")
    }),
  ])
}

const nested_source =
  "pub fn grade(score: Int) -> String {
  case score {
    1 -> case score {
      _ -> \"low\"
    }
    _ -> \"high\"
  }
}
"

fn create_root_package(name: String) -> String {
  create_package_with(name, [
    #("src/grade.gleam", nested_source),
    #("src/other/grade.gleam", nested_source),
  ])
}

fn create_rooted_standards(root: String) -> Standards {
  create_standards()
  |> set_root(root)
  |> add_rule(no_nested_case(max_depth: 1))
}

fn get_nested_line(path: String) -> String {
  path
  <> ":3:10: [Lint.NoNestedCase] case nested inside case, factor it into a helper"
}
