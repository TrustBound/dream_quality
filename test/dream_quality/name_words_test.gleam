//// The rule Naming.MaxWords: a name has few words.

import dream_quality
import dream_quality/rules/names.{name_words}
import dream_quality/sample.{create_expected_problem, run_rule}
import dream_test/matchers.{or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/snapshots
import matchers/have_problems.{have_problems}

pub fn tests() -> TestSuite {
  describe("Naming.MaxWords", [
    it("reports a function name with more words than the most", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: ["pub fn get_total_order_price(id: Int) -> Int {", "  id", "}"],
        )

      // Act
      let problems = run_rule(sample, name_words(max_words: 3))

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub fn get_total_order_price",
          message: "get_total_order_price has 4 words, the most is 3: leave out what the context already says",
        ),
      ])
      |> or_fail_with("Expected four words to be reported")
    }),
    it("reports a type name in camel case", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: ["pub type OrderLineItemPrice {", "  Price(cents: Int)", "}"],
        )

      // Act
      let problems = run_rule(sample, name_words(max_words: 3))

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub type OrderLineItemPrice",
          message: "OrderLineItemPrice has 4 words, the most is 3: leave out what the context already says",
        ),
      ])
      |> or_fail_with("Expected the words of the camel case name to count")
    }),
    it("accepts a name with exactly the most words", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: ["pub fn get_order_price(id: Int) -> Int {", "  id", "}"],
        )

      // Act
      let problems = run_rule(sample, name_words(max_words: 3))

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected three words to pass")
    }),
    it("counts the letters of an acronym as one word", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: ["pub type HTTPServerPool {", "  Pool(size: Int)", "}"],
        )

      // Act
      let problems = run_rule(sample, name_words(max_words: 3))

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected HTTP to be one word")
    }),
  ])
}
