//// The rule Tests.OneMatcherPerFile: a file has one matcher.

import dream_quality
import dream_quality/rules/tests.{one_matcher_per_file}
import dream_quality/sample.{create_expected_problem, run_rule}
import dream_test/matchers.{or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/snapshots
import matchers/have_problems.{have_problems}

pub fn tests() -> TestSuite {
  describe("Tests.OneMatcherPerFile", [
    it("reports a second matcher in a file", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "matchers/first",
          kind: dream_quality.Test,
          lines: [
            "import my_test/types.{type MatchResult}",
            "",
            "pub fn extract_first(result: MatchResult(List(a))) -> MatchResult(a) {",
            "  todo",
            "}",
            "",
            "pub fn extract_last(result: MatchResult(List(a))) -> MatchResult(a) {",
            "  todo",
            "}",
          ],
        )

      // Act
      let problems =
        run_rule(
          sample,
          one_matcher_per_file(type_name: "my_test/types.MatchResult"),
        )

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub fn extract_last",
          message: "this file has the matcher extract_first at line 3 already: move extract_last into a file of its own",
        ),
      ])
      |> or_fail_with("Expected the second matcher to be reported")
    }),
    it("finds the type through the name of its module", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "matchers/first",
          kind: dream_quality.Test,
          lines: [
            "import my_test/types",
            "",
            "pub fn extract_first(result: types.MatchResult(List(a))) -> types.MatchResult(a) {",
            "  todo",
            "}",
            "",
            "pub fn extract_last(result: types.MatchResult(List(a))) -> types.MatchResult(a) {",
            "  todo",
            "}",
          ],
        )

      // Act
      let problems =
        run_rule(
          sample,
          one_matcher_per_file(type_name: "my_test/types.MatchResult"),
        )

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub fn extract_last",
          message: "this file has the matcher extract_first at line 3 already: move extract_last into a file of its own",
        ),
      ])
      |> or_fail_with("Expected a qualified type to count")
    }),
    it("accepts a matcher and another public function", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "matchers/first",
          kind: dream_quality.Test,
          lines: [
            "import my_test/types.{type MatchResult}",
            "",
            "pub fn extract_first(result: MatchResult(List(a))) -> MatchResult(a) {",
            "  todo",
            "}",
            "",
            "pub fn describe_first(items: List(a)) -> String {",
            "  todo",
            "}",
          ],
        )

      // Act
      let problems =
        run_rule(
          sample,
          one_matcher_per_file(type_name: "my_test/types.MatchResult"),
        )

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected a function that is no matcher to pass")
    }),
    it("accepts a type of the same name from another module", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "matchers/first",
          kind: dream_quality.Test,
          lines: [
            "import other/types.{type MatchResult}",
            "",
            "pub fn extract_first(result: MatchResult(List(a))) -> MatchResult(a) {",
            "  todo",
            "}",
            "",
            "pub fn extract_last(result: MatchResult(List(a))) -> MatchResult(a) {",
            "  todo",
            "}",
          ],
        )

      // Act
      let problems =
        run_rule(
          sample,
          one_matcher_per_file(type_name: "my_test/types.MatchResult"),
        )

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected the module of the type to count")
    }),
    it("accepts a private second function", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "matchers/first",
          kind: dream_quality.Test,
          lines: [
            "import my_test/types.{type MatchResult}",
            "",
            "pub fn extract_first(result: MatchResult(List(a))) -> MatchResult(a) {",
            "  todo",
            "}",
            "",
            "fn fail(result: MatchResult(List(a))) -> MatchResult(a) {",
            "  todo",
            "}",
          ],
        )

      // Act
      let problems =
        run_rule(
          sample,
          one_matcher_per_file(type_name: "my_test/types.MatchResult"),
        )

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected a private function to pass")
    }),
    it("finds the type through an alias of its module", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "matchers/first",
          kind: dream_quality.Test,
          lines: [
            "import my_test/types as kinds",
            "import other/types",
            "",
            "pub fn extract_first(result: kinds.MatchResult(List(a))) -> kinds.MatchResult(a) {",
            "  todo",
            "}",
            "",
            "pub fn extract_last(size, result: kinds.MatchResult(List(a))) -> kinds.MatchResult(a) {",
            "  todo",
            "}",
          ],
        )

      // Act
      let problems =
        run_rule(
          sample,
          one_matcher_per_file(type_name: "my_test/types.MatchResult"),
        )

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub fn extract_last",
          message: "this file has the matcher extract_first at line 4 already: move extract_last into a file of its own",
        ),
      ])
      |> or_fail_with(
        "Expected the alias to give the module, and a parameter with no type to pass",
      )
    }),
  ])
}
