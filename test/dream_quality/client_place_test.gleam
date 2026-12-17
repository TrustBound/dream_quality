//// The rule Functions.ClientPlace: a client is the first parameter, or the last one without a label.

import dream_quality
import dream_quality/rules/code.{client_place}
import dream_quality/sample.{create_expected_problem, run_rule}
import dream_test/matchers.{or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/snapshots
import matchers/have_problems.{have_problems}

pub fn tests() -> TestSuite {
  describe("Functions.ClientPlace", [
    it("reports a connection between two plain parameters", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn save_order(id: Int, connection: Connection, order: Order) -> Nil {",
            "  Nil",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, client_place(types: ["Connection"]))

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub fn save_order",
          message: "connection is neither the first parameter nor the last one without a label: put it after the other parameters without a label",
        ),
      ])
      |> or_fail_with("Expected the connection in the middle to be reported")
    }),
    it("reports a connection with a label", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn save_order(order: Order, on connection: Connection) -> Nil {",
            "  Nil",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, client_place(types: ["Connection"]))

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub fn save_order",
          message: "connection is neither the first parameter nor the last one without a label: put it after the other parameters without a label",
        ),
      ])
      |> or_fail_with("Expected a labelled connection to be reported")
    }),
    it("accepts a connection that is the subject", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn close(connection: Connection, timeout: Int) -> Nil {",
            "  Nil",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, client_place(types: ["Connection"]))

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected the first parameter to pass")
    }),
    it(
      "accepts a connection after the plain parameters and before the labels",
      fn() {
        // Arrange
        let sample =
          snapshots.create_kit_sample_with(
            name: "shop",
            kind: dream_quality.Source,
            lines: [
              "pub fn save_order(order: Order, connection: Connection, by person: User) -> Nil {",
              "  Nil",
              "}",
            ],
          )

        // Act
        let problems = run_rule(sample, client_place(types: ["Connection"]))

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the last plain parameter to pass")
      },
    ),
    it("accepts a function with two connections", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn copy_order(id: Int, from: Connection, to: Connection) -> Nil {",
            "  Nil",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, client_place(types: ["Connection"]))

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected the rule to check only one connection")
    }),
    it("accepts parameters with no type", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn save_order(id, connection, order) -> Nil {",
            "  Nil",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, client_place(types: ["Connection"]))

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected a parameter with no type to pass")
    }),
  ])
}
