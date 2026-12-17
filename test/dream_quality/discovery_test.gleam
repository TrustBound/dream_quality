//// Finding the package for the command-line paths: the nearest folder
//// with a gleam.toml, one package for each run. The paths and patterns of
//// the run's standards are relative to that folder.

import dream_quality.{set_include, set_severity}
import dream_quality/severity.{Off}
import dream_quality/standards
import dream_test/matchers.{be_equal, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/expected.{format_nested_offense, nested_source, no_offenses}
import fixtures/packages.{create_package_with}
import fixtures/rule_sets.{create_standards_with, get_core_rules}
import fixtures/rules.{always_offending_rule}
import fixtures/standards_sets.{get_excluding_standards}
import gleam/list
import matchers/output.{output}
import matchers/run_cli.{run_cli}
import matchers/run_cli_with.{run_cli_with_standards}

pub fn tests() -> TestSuite {
  describe("finding the package", [
    it("matches patterns from the nearest package above a file", fn() {
      // Arrange
      let root =
        create_package_with("find-above", [
          #("src/sub/grade.gleam", nested_source),
          #("src/kept.gleam", "pub fn get_one() -> Int {\n  1\n}\n"),
        ])
      let run = get_excluding_standards(["src/sub/**"])

      // Act
      let result =
        [root <> "/src/sub/grade.gleam", root <> "/src/kept.gleam"]
        |> should
        |> run_cli_with_standards(run)

      // Assert
      result
      |> output()
      |> be_equal(no_offenses)
      |> or_fail_with("Expected the pattern to match from the package root")
    }),
    it("matches patterns from the package when the target is its folder", fn() {
      // Arrange
      let root =
        create_package_with("find-self", [
          #("src/grade.gleam", nested_source),
          #("test/kept_test.gleam", "pub fn get_one() -> Int {\n  1\n}\n"),
        ])
      let run = get_excluding_standards(["src/grade.gleam"])

      // Act
      let result =
        [root]
        |> should
        |> run_cli_with_standards(run)

      // Assert
      result
      |> output()
      |> be_equal(no_offenses)
      |> or_fail_with("Expected the pattern to match from the package root")
    }),
    it("names a path that has no package above it", fn() {
      // Arrange
      let path = "/no-such-root-xyz/src/main.gleam"

      // Act
      let result =
        [path]
        |> should
        |> run_cli()

      // Assert
      result
      |> output()
      |> be_equal(
        path
        <> ": no gleam.toml in this folder or in a folder above it\n\nThe run stopped with 1 diagnostic, so it is not complete. No problems.",
      )
      |> or_fail_with("Expected the missing package")
    }),
    it("names a file at the filesystem root that has no package", fn() {
      // Arrange
      let path = "/x.gleam"

      // Act
      let result =
        [path]
        |> should
        |> run_cli()

      // Assert
      result
      |> output()
      |> be_equal(
        path
        <> ": no gleam.toml in this folder or in a folder above it\n\nThe run stopped with 1 diagnostic, so it is not complete. No problems.",
      )
      |> or_fail_with("Expected the missing package at the root")
    }),
    it("reports a package manifest it cannot check", fn() {
      // Arrange
      let locked = packages.fixture_root <> "/locked-manifest"
      packages.create_locked_directory(locked)

      // Act
      let result =
        [locked <> "/src/main.gleam"]
        |> should
        |> run_cli()
      packages.set_full_permissions(locked)
      packages.remove_paths([locked])

      // Assert
      result
      |> output()
      |> be_equal(
        locked
        <> "/src/gleam.toml: could not read: Permission denied\n\nThe run stopped with 1 diagnostic, so it is not complete. No problems.",
      )
      |> or_fail_with("Expected the manifest that could not be checked")
    }),
    it("checks a package that holds only gleam.toml and src", fn() {
      // Arrange
      let root = packages.create_package("plain-package")
      packages.save_file(root <> "/src/grade.gleam", nested_source)

      // Act
      let result =
        [root]
        |> should
        |> run_cli()

      // Assert
      result
      |> output()
      |> be_equal(format_nested_offense(root, "src/grade.gleam", "error"))
      |> or_fail_with("Expected the nested case of the package")
    }),
    it("lints several paths of the same package", fn() {
      // Arrange
      let root =
        create_package_with("same-package", [
          #("src/grade.gleam", nested_source),
          #("src/other.gleam", "pub fn run() -> Int {\n  1\n}\n"),
        ])

      // Act
      let result =
        [root <> "/src/grade.gleam", root <> "/src/other.gleam"]
        |> should
        |> run_cli()

      // Assert
      result
      |> output()
      |> be_equal(format_nested_offense(root, "src/grade.gleam", "error"))
      |> or_fail_with("Expected one package and one offense")
    }),
    it("rejects paths from different packages", fn() {
      // Arrange
      let first = create_package_with("package-a", [])
      let second = create_package_with("package-b", [])

      // Act
      let result =
        [first <> "/src/main.gleam", second <> "/src/main.gleam"]
        |> should
        |> run_cli()

      // Assert
      result
      |> output()
      |> be_equal(
        second
        <> "/src/main.gleam: belongs to a different package than the first path\n\nThe run stopped with 1 diagnostic, so it is not complete. No problems.",
      )
      |> or_fail_with("Expected the second package to be named")
    }),
    it("lets command-line paths replace the paths of the standards", fn() {
      // Arrange
      let root =
        create_package_with("paths-replaced", [
          #("test/grade.gleam", nested_source),
        ])
      let run =
        create_standards_with(get_core_rules())
        |> standards.set_paths(["src"])

      // Act
      let result =
        [root <> "/test/grade.gleam"]
        |> should
        |> run_cli_with_standards(run)

      // Assert
      result
      |> output()
      |> be_equal(format_nested_offense(root, "test/grade.gleam", "error"))
      |> or_fail_with(
        "Expected the file outside the paths of the standards to be linted",
      )
    }),
    it("lints the whole package when the standards set no paths", fn() {
      // Arrange: no command-line path either, so the package is the one
      // around the current directory, this repo. Only one file reports. The
      // core rules are in the run but off, so the nolint comments of the
      // repo name known rules.
      let run =
        create_standards_with([
          always_offending_rule()
            |> set_include(["src/dream_quality/severity.gleam"]),
          ..list.map(get_core_rules(), set_severity(_, Off))
        ])
        |> standards.set_paths([])
        |> standards.set_exclude([
          "fixtures/bad.gleam",
          "fixtures/cli/broken.gleam",
        ])

      // Act
      let result =
        []
        |> should
        |> run_cli_with_standards(run)

      // Assert
      result
      |> output()
      |> be_equal(
        "Test.Always, 1 error\nsrc/dream_quality/severity.gleam:1:1: [Test.Always] always\n\nOff: Lint.NoNestedCase, Lint.NoErrorDiscard, Naming.NoModulePrefix\n1 problem.",
      )
      |> or_fail_with("Expected the walk of the whole package")
    }),
  ])
}
