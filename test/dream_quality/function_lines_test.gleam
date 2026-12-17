//// The rule Functions.MaxLines: a function has few lines.

import dream_quality
import dream_quality/rules/code.{function_lines}
import dream_quality/sample.{create_expected_problem, run_rule}
import dream_test/matchers.{or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/snapshots
import matchers/have_problems.{have_problems}

pub fn tests() -> TestSuite {
  describe("Functions.MaxLines", [
    it("reports a function with more lines than the most", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn get_total(order: Order) -> Int {",
            "  let price = order.price",
            "  let tax = price / 5",
            "  price + tax",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, function_lines(max_lines: 4))

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub fn get_total",
          message: "get_total has 5 lines, the most is 4: move a step into a function of its own",
        ),
      ])
      |> or_fail_with("Expected five lines to be reported")
    }),
    it("accepts a function with exactly the most lines", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn get_total(order: Order) -> Int {",
            "  let price = order.price",
            "  price + price / 5",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, function_lines(max_lines: 4))

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected four lines to pass")
    }),
    it("does not count the doc comment", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "/// Gets the total.",
            "///",
            "/// Returns the price with the tax.",
            "pub fn get_total(order: Order) -> Int {",
            "  let price = order.price",
            "  price + price / 5",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, function_lines(max_lines: 4))

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected the doc comment to stay out of the count")
    }),
    it("counts the empty lines inside the function", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn get_total(order: Order) -> Int {",
            "  let price = order.price",
            "",
            "  price + price / 5",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, function_lines(max_lines: 4))

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub fn get_total",
          message: "get_total has 5 lines, the most is 4: move a step into a function of its own",
        ),
      ])
      |> or_fail_with("Expected an empty line to count")
    }),
  ])
}
