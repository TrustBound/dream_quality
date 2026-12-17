//// The rule Naming.BannedFirstWords: no function name starts with a banned word.

import dream_quality
import dream_quality/rules/names.{banned_first_words}
import dream_quality/sample.{create_expected_problem, run_rule}
import dream_test/matchers.{or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/snapshots
import matchers/have_problems.{have_problems}

pub fn tests() -> TestSuite {
  describe("Naming.BannedFirstWords", [
    it("reports a function that starts with a banned word", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: ["pub fn process_order(id: Int) -> Int {", "  id", "}"],
        )

      // Act
      let problems =
        run_rule(sample, banned_first_words(words: ["process", "handle"]))

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub fn process_order",
          message: "process_order starts with process, which your standards ban as a first word: start it with a verb that names the job",
        ),
      ])
      |> or_fail_with("Expected process_order to be reported")
    }),
    it("reports a private function too", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: ["fn handle_order(id: Int) -> Int {", "  id", "}"],
        )

      // Act
      let problems =
        run_rule(sample, banned_first_words(words: ["process", "handle"]))

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "fn handle_order",
          message: "handle_order starts with handle, which your standards ban as a first word: start it with a verb that names the job",
        ),
      ])
      |> or_fail_with("Expected a private function to be reported")
    }),
    it("accepts a name of one word", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: ["pub fn process(id: Int) -> Int {", "  id", "}"],
        )

      // Act
      let problems =
        run_rule(sample, banned_first_words(words: ["process", "handle"]))

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with(
        "Expected a name of one word to pass, as it can be a noun",
      )
    }),
    it("accepts a banned word later in the name", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: ["pub fn start_process(id: Int) -> Int {", "  id", "}"],
        )

      // Act
      let problems =
        run_rule(sample, banned_first_words(words: ["process", "handle"]))

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected only the first word to count")
    }),
    it("accepts a first word that only starts like a banned word", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: ["pub fn processor_count(id: Int) -> Int {", "  id", "}"],
        )

      // Act
      let problems =
        run_rule(sample, banned_first_words(words: ["process", "handle"]))

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected a whole word to be needed")
    }),
  ])
}
