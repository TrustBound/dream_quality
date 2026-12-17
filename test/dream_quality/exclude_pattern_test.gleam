//// The exclude patterns: literal paths, `*` inside one segment, and `**`
//// across segments, each proved on a real package through the command line.
//// A pattern that matches no file of the package is reported, so a test of
//// a pattern that does not match sees that diagnostic beside the problem.

import dream_quality/standards.{set_root}
import dream_test/matchers.{be_equal, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/expected.{
  format_nested_group, format_unmatched_exclude, nested_source, no_problems,
}
import fixtures/packages.{create_package_with}
import fixtures/standards_sets.{get_excluding_standards}
import matchers/output.{output}
import matchers/run_terminal.{run_terminal}

/// A clean file that no exclude pattern of these tests matches, so each run
/// checks a file.
const kept_source = "pub fn get_one() -> Int {\n  1\n}\n"

pub fn tests() -> TestSuite {
  describe("exclude patterns", [
    it("excludes the file a literal pattern names", fn() {
      // Arrange
      let root =
        create_package_with("glob-0", [
          #("src/grade.gleam", nested_source),
          #("test/kept_test.gleam", kept_source),
        ])

      // Act
      let result =
        get_excluding_standards(["src/grade.gleam"])
        |> set_root(root)
        |> should
        |> run_terminal()

      // Assert
      result
      |> output()
      |> be_equal(no_problems)
      |> or_fail_with("Expected the file to be excluded")
    }),
    it("checks a file that a different literal pattern names", fn() {
      // Arrange
      let root =
        create_package_with("glob-1", [#("src/grade.gleam", nested_source)])

      // Act
      let result =
        get_excluding_standards(["src/other.gleam"])
        |> set_root(root)
        |> should
        |> run_terminal()

      // Assert
      result
      |> output()
      |> be_equal(format_unmatched_exclude(
        "src/other.gleam",
        format_nested_group(root, "src/grade.gleam", "error"),
      ))
      |> or_fail_with("Expected the file to be checked")
    }),
    it("checks a file when the pattern is longer than its path", fn() {
      // Arrange
      let root =
        create_package_with("glob-2", [#("src/grade.gleam", nested_source)])

      // Act
      let result =
        get_excluding_standards(["src/grade.gleam/more"])
        |> set_root(root)
        |> should
        |> run_terminal()

      // Assert
      result
      |> output()
      |> be_equal(format_unmatched_exclude(
        "src/grade.gleam/more",
        format_nested_group(root, "src/grade.gleam", "error"),
      ))
      |> or_fail_with("Expected the file to be checked")
    }),
    it("checks a file when the pattern has an empty segment", fn() {
      // Arrange
      let root =
        create_package_with("glob-3", [#("src/grade.gleam", nested_source)])

      // Act
      let result =
        get_excluding_standards(["src//grade.gleam"])
        |> set_root(root)
        |> should
        |> run_terminal()

      // Assert
      result
      |> output()
      |> be_equal(format_unmatched_exclude(
        "src//grade.gleam",
        format_nested_group(root, "src/grade.gleam", "error"),
      ))
      |> or_fail_with("Expected the file to be checked")
    }),
    it("checks a folder whose name only holds the pattern's segment", fn() {
      // Arrange
      let root =
        create_package_with("glob-4", [
          #("src/xpoolx/grade.gleam", nested_source),
        ])

      // Act
      let result =
        get_excluding_standards(["src/pool/grade.gleam"])
        |> set_root(root)
        |> should
        |> run_terminal()

      // Assert
      result
      |> output()
      |> be_equal(format_unmatched_exclude(
        "src/pool/grade.gleam",
        format_nested_group(root, "src/xpoolx/grade.gleam", "error"),
      ))
      |> or_fail_with("Expected the file to be checked")
    }),
    it("excludes a file that a star in one segment matches", fn() {
      // Arrange
      let root =
        create_package_with("glob-5", [
          #("src/grade.gleam", nested_source),
          #("test/kept_test.gleam", kept_source),
        ])

      // Act
      let result =
        get_excluding_standards(["src/*.gleam"])
        |> set_root(root)
        |> should
        |> run_terminal()

      // Assert
      result
      |> output()
      |> be_equal(no_problems)
      |> or_fail_with("Expected the file to be excluded")
    }),
    it("keeps a star inside one segment", fn() {
      // Arrange
      let root =
        create_package_with("glob-6", [#("src/sub/grade.gleam", nested_source)])

      // Act
      let result =
        get_excluding_standards(["src/*.gleam"])
        |> set_root(root)
        |> should
        |> run_terminal()

      // Assert
      result
      |> output()
      |> be_equal(format_unmatched_exclude(
        "src/*.gleam",
        format_nested_group(root, "src/sub/grade.gleam", "error"),
      ))
      |> or_fail_with("Expected the file to be checked")
    }),
    it("excludes any folder name for a segment that is only a star", fn() {
      // Arrange
      let root =
        create_package_with("glob-7", [
          #("src/sub/grade.gleam", nested_source),
          #("test/kept_test.gleam", kept_source),
        ])

      // Act
      let result =
        get_excluding_standards(["src/*/grade.gleam"])
        |> set_root(root)
        |> should
        |> run_terminal()

      // Assert
      result
      |> output()
      |> be_equal(no_problems)
      |> or_fail_with("Expected the file to be excluded")
    }),
    it("anchors the part before a star at the start of the segment", fn() {
      // Arrange
      let root =
        create_package_with("glob-8", [#("src/grade.gleam", nested_source)])

      // Act
      let result =
        get_excluding_standards(["src/rade*"])
        |> set_root(root)
        |> should
        |> run_terminal()

      // Assert
      result
      |> output()
      |> be_equal(format_unmatched_exclude(
        "src/rade*",
        format_nested_group(root, "src/grade.gleam", "error"),
      ))
      |> or_fail_with("Expected the file to be checked")
    }),
    it("anchors the part after a star at the end of the segment", fn() {
      // Arrange
      let root =
        create_package_with("glob-9", [#("src/grade.gleam", nested_source)])

      // Act
      let result =
        get_excluding_standards(["src/*.gle"])
        |> set_root(root)
        |> should
        |> run_terminal()

      // Assert
      result
      |> output()
      |> be_equal(format_unmatched_exclude(
        "src/*.gle",
        format_nested_group(root, "src/grade.gleam", "error"),
      ))
      |> or_fail_with("Expected the file to be checked")
    }),
    it("excludes a file that two stars match in order", fn() {
      // Arrange
      let root =
        create_package_with("glob-10", [
          #("src/grade.gleam", nested_source),
          #("test/kept_test.gleam", kept_source),
        ])

      // Act
      let result =
        get_excluding_standards(["src/g*d*.gleam"])
        |> set_root(root)
        |> should
        |> run_terminal()

      // Assert
      result
      |> output()
      |> be_equal(no_problems)
      |> or_fail_with("Expected the file to be excluded")
    }),
    it("excludes a file that three stars match in order", fn() {
      // Arrange
      let root =
        create_package_with("glob-11", [
          #("src/grade.gleam", nested_source),
          #("test/kept_test.gleam", kept_source),
        ])

      // Act
      let result =
        get_excluding_standards(["src/*r*d*.gleam"])
        |> set_root(root)
        |> should
        |> run_terminal()

      // Assert
      result
      |> output()
      |> be_equal(no_problems)
      |> or_fail_with("Expected the file to be excluded")
    }),
    it("checks a file when a middle part never occurs", fn() {
      // Arrange
      let root =
        create_package_with("glob-12", [#("src/grade.gleam", nested_source)])

      // Act
      let result =
        get_excluding_standards(["src/g*z*.gleam"])
        |> set_root(root)
        |> should
        |> run_terminal()

      // Assert
      result
      |> output()
      |> be_equal(format_unmatched_exclude(
        "src/g*z*.gleam",
        format_nested_group(root, "src/grade.gleam", "error"),
      ))
      |> or_fail_with("Expected the file to be checked")
    }),
    it("checks a file when the parts between stars are out of order", fn() {
      // Arrange
      let root =
        create_package_with("glob-13", [#("src/grade.gleam", nested_source)])

      // Act
      let result =
        get_excluding_standards(["src/*d*r*.gleam"])
        |> set_root(root)
        |> should
        |> run_terminal()

      // Assert
      result
      |> output()
      |> be_equal(format_unmatched_exclude(
        "src/*d*r*.gleam",
        format_nested_group(root, "src/grade.gleam", "error"),
      ))
      |> or_fail_with("Expected the file to be checked")
    }),
    it("checks a file when the parts around a star overlap", fn() {
      // Arrange
      let root =
        create_package_with("glob-14", [#("src/grade.gleam", nested_source)])

      // Act
      let result =
        get_excluding_standards(["src/grad*ade.gleam"])
        |> set_root(root)
        |> should
        |> run_terminal()

      // Assert
      result
      |> output()
      |> be_equal(format_unmatched_exclude(
        "src/grad*ade.gleam",
        format_nested_group(root, "src/grade.gleam", "error"),
      ))
      |> or_fail_with("Expected the file to be checked")
    }),
    it("excludes every file under a folder with a double star", fn() {
      // Arrange
      let root =
        create_package_with("glob-15", [
          #("src/sub/deep/grade.gleam", nested_source),
          #("test/kept_test.gleam", kept_source),
        ])

      // Act
      let result =
        get_excluding_standards(["src/**"])
        |> set_root(root)
        |> should
        |> run_terminal()

      // Assert
      result
      |> output()
      |> be_equal(no_problems)
      |> or_fail_with("Expected the file to be excluded")
    }),
    it("checks a file outside the folder of a double star", fn() {
      // Arrange
      let root =
        create_package_with("glob-16", [#("src/grade.gleam", nested_source)])

      // Act
      let result =
        get_excluding_standards(["test/**"])
        |> set_root(root)
        |> should
        |> run_terminal()

      // Assert
      result
      |> output()
      |> be_equal(format_unmatched_exclude(
        "test/**",
        format_nested_group(root, "src/grade.gleam", "error"),
      ))
      |> or_fail_with("Expected the file to be checked")
    }),
    it("excludes a file at any depth with a leading double star", fn() {
      // Arrange
      let root =
        create_package_with("glob-17", [
          #("src/sub/grade.gleam", nested_source),
          #("test/kept_test.gleam", kept_source),
        ])

      // Act
      let result =
        get_excluding_standards(["**/grade.gleam"])
        |> set_root(root)
        |> should
        |> run_terminal()

      // Assert
      result
      |> output()
      |> be_equal(no_problems)
      |> or_fail_with("Expected the file to be excluded")
    }),
    it("lets a leading double star stand for no folder", fn() {
      // Arrange
      let root =
        create_package_with("glob-18", [
          #("src/grade.gleam", nested_source),
          #("test/kept_test.gleam", kept_source),
        ])

      // Act
      let result =
        get_excluding_standards(["**/src/grade.gleam"])
        |> set_root(root)
        |> should
        |> run_terminal()

      // Assert
      result
      |> output()
      |> be_equal(no_problems)
      |> or_fail_with("Expected the file to be excluded")
    }),
    it("stops the run when a bare double star excludes every file", fn() {
      // Arrange
      let root =
        create_package_with("glob-19", [#("src/grade.gleam", nested_source)])

      // Act
      let result =
        get_excluding_standards(["**"])
        |> set_root(root)
        |> should
        |> run_terminal()

      // Assert
      result
      |> output()
      |> be_equal(
        "the run has no Gleam file to check: the paths hold none, or the exclude of the run covers them all",
      )
      |> or_fail_with("Expected the file to be excluded")
    }),
    it("lets a double star in the middle stand for no folder", fn() {
      // Arrange
      let root =
        create_package_with("glob-20", [
          #("src/grade.gleam", nested_source),
          #("test/kept_test.gleam", kept_source),
        ])

      // Act
      let result =
        get_excluding_standards(["src/**/grade.gleam"])
        |> set_root(root)
        |> should
        |> run_terminal()

      // Assert
      result
      |> output()
      |> be_equal(no_problems)
      |> or_fail_with("Expected the file to be excluded")
    }),
    it("checks a file when the path ends before the pattern", fn() {
      // Arrange
      let root =
        create_package_with("glob-21", [#("src/grade.gleam", nested_source)])

      // Act
      let result =
        get_excluding_standards(["src/**/sub/grade.gleam"])
        |> set_root(root)
        |> should
        |> run_terminal()

      // Assert
      result
      |> output()
      |> be_equal(format_unmatched_exclude(
        "src/**/sub/grade.gleam",
        format_nested_group(root, "src/grade.gleam", "error"),
      ))
      |> or_fail_with("Expected the file to be checked")
    }),
    it(
      "checks a deep file against many double stars without slowing down",
      fn() {
        // Arrange
        let root =
          create_package_with("glob-22", [
            #("src/a/b/c/d/e/f/g/h/i/j/grade.gleam", nested_source),
          ])

        // Act
        let result =
          get_excluding_standards([
            "**/**/**/**/**/**/**/**/**/**/**/**/x.gleam",
          ])
          |> set_root(root)
          |> should
          |> run_terminal()

        // Assert
        result
        |> output()
        |> be_equal(format_unmatched_exclude(
          "**/**/**/**/**/**/**/**/**/**/**/**/x.gleam",
          format_nested_group(
            root,
            "src/a/b/c/d/e/f/g/h/i/j/grade.gleam",
            "error",
          ),
        ))
        |> or_fail_with("Expected the file to be checked")
      },
    ),
  ])
}
