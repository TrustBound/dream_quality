//// The rule Types.MaxBoolFields: a constructor has few `Bool` fields.

import dream_quality
import dream_quality/rules/code.{bool_fields}
import dream_quality/sample.{create_expected_problem, run_rule}
import dream_test/matchers.{or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/snapshots
import matchers/have_problems.{have_problems}

pub fn tests() -> TestSuite {
  describe("Types.MaxBoolFields", [
    it("reports a constructor with more Bool fields than the most", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub type Order {",
            "  Order(is_paid: Bool, is_sent: Bool, is_open: Bool)",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, bool_fields(max_fields: 2))

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub type Order",
          message: "Order has 3 Bool fields, the most is 2: make the states a type of their own",
        ),
      ])
      |> or_fail_with("Expected three Bool fields to be reported")
    }),
    it("accepts a constructor with exactly the most Bool fields", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub type Order {",
            "  Order(id: Int, is_paid: Bool, is_sent: Bool)",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, bool_fields(max_fields: 2))

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected two Bool fields to pass")
    }),
    it("counts each constructor apart", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub type Order {",
            "  Open(is_paid: Bool, is_sent: Bool)",
            "  Closed(is_paid: Bool, is_sent: Bool)",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, bool_fields(max_fields: 2))

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected the fields of two constructors not to add up")
    }),
    it("does not count a Bool inside another type", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub type Order {",
            "  Order(a: Option(Bool), b: List(Bool), c: Bool)",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, bool_fields(max_fields: 2))

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected only fields of the type Bool to count")
    }),
  ])
}
