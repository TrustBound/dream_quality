//// The rule Types.NoPairedOptions: two `Option` fields are not always set together.

import dream_quality
import dream_quality/rules/code.{no_paired_options}
import dream_quality/sample.{create_expected_problem, run_rule}
import dream_test/matchers.{or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/snapshots
import matchers/have_problems.{have_problems}

pub fn tests() -> TestSuite {
  describe("Types.NoPairedOptions", [
    it("reports two fields that each place sets together", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub opaque type Order {",
            "  Order(id: Int, paid_on: Option(String), receipt: Option(String))",
            "}",
            "",
            "pub fn create_open(id: Int) -> Order {",
            "  Order(id: id, paid_on: None, receipt: None)",
            "}",
            "",
            "pub fn create_paid(id: Int, day: String) -> Order {",
            "  Order(id, Some(day), Some(\"receipt\"))",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_paired_options())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub opaque type Order",
          message: "each place that builds Order sets both paid_on and receipt, or leaves both empty: put them together in one Option of a type of their own",
        ),
      ])
      |> or_fail_with("Expected the pair to be reported")
    }),
    it("accepts a place that sets one field and leaves the other empty", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "type Order {",
            "  Order(paid_on: Option(String), receipt: Option(String))",
            "}",
            "",
            "pub fn create_orders() -> List(Order) {",
            "  [Order(None, None), Order(Some(\"day\"), None)]",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_paired_options())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected a mixed place to pass")
    }),
    it("accepts a place that gives a variable", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "type Order {",
            "  Order(paid_on: Option(String), receipt: Option(String))",
            "}",
            "",
            "pub fn create_order(day: Option(String)) -> Order {",
            "  Order(day, None)",
            "}",
            "",
            "pub fn create_empty() -> Order {",
            "  Order(None, None)",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_paired_options())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected an unknown value to stop the rule")
    }),
    it("accepts a record update that sets one of the two", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "type Order {",
            "  Order(paid_on: Option(String), receipt: Option(String))",
            "}",
            "",
            "pub fn create_empty() -> Order {",
            "  Order(None, None)",
            "}",
            "",
            "pub fn pay(order: Order) -> Order {",
            "  Order(..order, paid_on: Some(\"day\"))",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_paired_options())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected the update to keep the other field unknown")
    }),
    it("accepts a public type, which users can build", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub type Order {",
            "  Order(paid_on: Option(String), receipt: Option(String))",
            "}",
            "",
            "pub fn create_empty() -> Order {",
            "  Order(None, None)",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_paired_options())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected a public type to pass")
    }),
    it("accepts a constructor that the module passes as a value", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "type Order {",
            "  Order(paid_on: Option(String), receipt: Option(String))",
            "}",
            "",
            "pub fn create_empty() -> Order {",
            "  Order(None, None)",
            "}",
            "",
            "pub fn get_builder() -> fn(Option(String), Option(String)) -> Order {",
            "  Order",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_paired_options())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected a use that is not a call to stop the rule")
    }),
    it(
      "names the fields with a label when a constructor also has fields without one",
      fn() {
        // Arrange
        let sample =
          snapshots.create_kit_sample_with(
            name: "shop",
            kind: dream_quality.Source,
            lines: [
              "type Order {",
              "  Order(Int, paid_on: Option(String), receipt: Option(String))",
              "}",
              "",
              "pub fn create_empty() -> Order {",
              "  Order(1, None, None)",
              "}",
              "",
              "pub fn create_paid() -> Order {",
              "  Order(2, paid_on: Some(\"day\"), receipt: Some(\"receipt\"))",
              "}",
            ],
          )

        // Act
        let problems = run_rule(sample, no_paired_options())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "type Order",
            message: "each place that builds Order sets both paid_on and receipt, or leaves both empty: put them together in one Option of a type of their own",
          ),
        ])
        |> or_fail_with(
          "Expected the fields with a label to be found after a field without one",
        )
      },
    ),
  ])
}
