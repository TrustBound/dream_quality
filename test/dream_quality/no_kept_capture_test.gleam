//// The rule Lint.NoKeptCapture: a capture goes straight to a function.

import dream_quality
import dream_quality/rules/code.{no_kept_capture}
import dream_quality/sample.{create_expected_problem, run_rule}
import dream_test/matchers.{or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/snapshots
import matchers/have_problems.{have_problems}

pub fn tests() -> TestSuite {
  describe("Lint.NoKeptCapture", [
    it("reports a capture that a function returns", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn create_discount(percent: Int) -> fn(Order) -> Order {",
            "  discount_order(_, percent)",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_kept_capture())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "discount_order(_, percent)",
          message: "this capture is returned, so the caller gets a closure: return a value, or pass the capture straight to a function",
        ),
      ])
      |> or_fail_with("Expected the returned capture to be reported")
    }),
    it("reports a capture that a let keeps", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn discount_orders(orders: List(Order), percent: Int) -> List(Order) {",
            "  let discount = discount_order(_, percent)",
            "  map(orders, discount)",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_kept_capture())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "discount_order(_, percent)",
          message: "a let keeps this capture, so it is a closure: pass it straight to a function",
        ),
      ])
      |> or_fail_with("Expected the kept capture to be reported")
    }),
    it("reports a capture that a branch of a case returns", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn create_rule(percent: Int) -> fn(Order) -> Order {",
            "  case percent {",
            "    0 -> keep_order",
            "    _ -> discount_order(_, percent)",
            "  }",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_kept_capture())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "discount_order(_, percent)",
          message: "this capture is returned, so the caller gets a closure: return a value, or pass the capture straight to a function",
        ),
      ])
      |> or_fail_with("Expected the capture in the last branch to be reported")
    }),
    it("accepts a capture that goes straight to a function", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn discount_orders(orders: List(Order), percent: Int) -> List(Order) {",
            "  map(orders, discount_order(_, percent))",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_kept_capture())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected a passed capture to pass")
    }),
    it("accepts a pipe into a capture as the last step", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn discount_first(order: Order, percent: Int) -> Order {",
            "  order |> discount_order(_, percent)",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_kept_capture())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected a pipe that calls the capture to pass")
    }),
    it("reports a capture that an anonymous function returns", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn create_rules(percents: List(Int)) -> List(fn(Order) -> Order) {",
            "  map(percents, fn(percent) { discount_order(_, percent) })",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_kept_capture())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "discount_order(_, percent)",
          message: "this capture is returned, so the caller gets a closure: return a value, or pass the capture straight to a function",
        ),
      ])
      |> or_fail_with(
        "Expected the capture at the end of the anonymous function to be reported",
      )
    }),
    it("reports a capture at the end of a block", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn create_rule(percent: Int) -> fn(Order) -> Order {",
            "  {",
            "    let rate = percent * 2",
            "    discount_order(_, rate)",
            "  }",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_kept_capture())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "discount_order(_, rate)",
          message: "this capture is returned, so the caller gets a closure: return a value, or pass the capture straight to a function",
        ),
      ])
      |> or_fail_with(
        "Expected the capture at the end of the block to be reported",
      )
    }),
    it("accepts a function that ends with a let", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn count(items: List(Int)) -> Int {",
            "  let total = length(items)",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_kept_capture())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected a let at the end to give no capture")
    }),
  ])
}
