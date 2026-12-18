//// The root of the standards: with `set_root`, the standards of a project
//// of their own check a package in another folder. Each path of the run is
//// relative to that root.

import dream_test/matchers.{be_equal, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/commands.{
  NoNestedCase, RootedStandards, ScopedStandards, run_in_vm,
}
import fixtures/packages.{get_current_directory}
import fixtures/root_packages.{
  create_root_package, create_rooted_standards, get_nested_line,
}
import fixtures/standards_runs.{run_with_terminal}
import simplifile

pub fn tests() -> TestSuite {
  describe("the root of the standards", [
    it("checks the whole package at the root", fn() {
      // Arrange
      let root = create_root_package("root-whole")

      // Act
      let outcome = run_with_terminal(create_rooted_standards(root))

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
      let outcome =
        run_in_vm(
          arguments: ["src/other"],
          standards: RootedStandards(rules: [NoNestedCase(max_depth: 1)], root:),
        )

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
    it("names the folder above a path that it cannot look in", fn() {
      // Arrange
      let root = create_root_package("root-locked")
      let locked = root <> "/locked"
      let assert Ok(Nil) = simplifile.create_directory_all(locked <> "/src")
      let assert Ok(Nil) = simplifile.set_permissions_octal(locked, 0o000)

      // Act
      let outcome =
        run_in_vm(
          arguments: ["locked/src"],
          standards: RootedStandards(rules: [NoNestedCase(max_depth: 1)], root:),
        )
      let assert Ok(Nil) = simplifile.set_permissions_octal(locked, 0o755)

      // Assert
      #(outcome.exit_code, outcome.output)
      |> should
      |> be_equal(#(
        2,
        root <> "/locked/gleam.toml: could not read: Permission denied",
      ))
      |> or_fail_with("Expected the gleam.toml that it cannot look for")
    }),
    it(
      "names the folder above a path of the rule file that it cannot look in",
      fn() {
        // Arrange
        let root = create_root_package("root-locked-paths")
        let locked = root <> "/locked"
        let assert Ok(Nil) = simplifile.create_directory_all(locked <> "/src")
        let assert Ok(Nil) = simplifile.set_permissions_octal(locked, 0o000)

        // Act
        let outcome =
          run_in_vm(
            arguments: [],
            standards: ScopedStandards(
              rules: [NoNestedCase(max_depth: 1)],
              root:,
              paths: ["locked/src"],
              exclude: [],
            ),
          )
        let assert Ok(Nil) = simplifile.set_permissions_octal(locked, 0o755)

        // Assert
        #(outcome.exit_code, outcome.output)
        |> should
        |> be_equal(#(
          2,
          root <> "/locked/gleam.toml: could not read: Permission denied",
        ))
        |> or_fail_with("Expected the gleam.toml that it cannot look for")
      },
    ),
    it("names a path that links to a place that it cannot see", fn() {
      // Arrange
      let root = create_root_package("root-locked-link")
      let locked = root <> "/locked"
      let assert Ok(Nil) = simplifile.create_directory_all(locked <> "/inner")
      let assert Ok(Nil) =
        simplifile.create_symlink("locked/inner", root <> "/inner")
      let assert Ok(Nil) = simplifile.set_permissions_octal(locked, 0o000)

      // Act
      let outcome =
        run_in_vm(
          arguments: ["inner"],
          standards: RootedStandards(rules: [NoNestedCase(max_depth: 1)], root:),
        )
      let assert Ok(Nil) = simplifile.set_permissions_octal(locked, 0o755)

      // Assert
      #(outcome.exit_code, outcome.output)
      |> should
      |> be_equal(#(2, root <> "/inner: could not read: Permission denied"))
      |> or_fail_with("Expected the link that it cannot follow")
    }),
    it("keeps a path from the root of the file system as it is", fn() {
      // Arrange
      let root = create_root_package("root-absolute")
      let path = get_current_directory() <> "/" <> root <> "/src/other"

      // Act
      let outcome =
        run_in_vm(
          arguments: [path],
          standards: RootedStandards(rules: [NoNestedCase(max_depth: 1)], root:),
        )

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
      let outcome = run_with_terminal(create_rooted_standards(root <> "/src"))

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
      let outcome = run_with_terminal(create_rooted_standards(root))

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
