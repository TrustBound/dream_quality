//// The rule Lint.NoHiddenUnusedParameter: a private function that the module only calls has no `_` parameter.

import dream_quality
import dream_quality/rules/code.{no_hidden_unused_parameter}
import dream_quality/sample.{create_expected_problem, run_rule}
import dream_test/matchers.{or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/snapshots
import matchers/have_problems.{have_problems}

pub fn tests() -> TestSuite {
  describe("Lint.NoHiddenUnusedParameter", [
    it(
      "reports a hidden parameter of a function that the module only calls",
      fn() {
        // Arrange
        let sample =
          snapshots.create_kit_sample_with(
            name: "shop",
            kind: dream_quality.Source,
            lines: [
              "pub fn get_total(order: Order) -> Int {",
              "  add_tax(order.total, 20)",
              "}",
              "",
              "fn add_tax(total: Int, _rate: Int) -> Int {",
              "  total",
              "}",
            ],
          )

        // Act
        let problems = run_rule(sample, no_hidden_unused_parameter())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "fn add_tax",
            message: "_rate is never used, and each use of add_tax is a call: remove the parameter from add_tax and from each call",
          ),
        ])
        |> or_fail_with("Expected _rate to be reported")
      },
    ),
    it("reports a hidden parameter of a function that a pipe calls", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn get_total(order: Order) -> Int {",
            "  order.total |> add_tax(20)",
            "}",
            "",
            "fn add_tax(total: Int, _rate: Int) -> Int {",
            "  total",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_hidden_unused_parameter())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "fn add_tax",
          message: "_rate is never used, and each use of add_tax is a call: remove the parameter from add_tax and from each call",
        ),
      ])
      |> or_fail_with("Expected a call through a pipe to count as a call")
    }),
    it("accepts a function that the module passes as a value", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn get_totals(orders: List(Int)) -> List(Int) {",
            "  fold(orders, [], add_total)",
            "}",
            "",
            "fn add_total(totals: List(Int), _total: Int) -> List(Int) {",
            "  totals",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_hidden_unused_parameter())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected an interface to be able to need the parameter")
    }),
    it("accepts a function that a capture uses", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn get_totals(orders: List(Int)) -> List(Int) {",
            "  map(orders, add_tax(_, 20))",
            "}",
            "",
            "fn add_tax(total: Int, _rate: Int) -> Int {",
            "  total",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_hidden_unused_parameter())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected a capture to count as a use that is not a call")
    }),
    it("accepts a public function, which other modules can use", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn add_tax(total: Int, _rate: Int) -> Int {",
            "  total",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_hidden_unused_parameter())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected a public function to pass")
    }),
    it("accepts a function that a constant names", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "const handler = add_tax",
            "",
            "pub fn get_total(order: Order) -> Int {",
            "  add_tax(order.total, 20)",
            "}",
            "",
            "fn add_tax(total: Int, _rate: Int) -> Int {",
            "  total",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_hidden_unused_parameter())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected a constant to be a use that is not a call")
    }),
    it("accepts an external function that the module only calls", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn save(key: String) -> Nil {",
            "  put_term(key, 1)",
            "}",
            "",
            "@external(erlang, \"persistent_term\", \"put\")",
            "fn put_term(key: String, _value: Int) -> Nil",
          ],
        )

      // Act
      let problems = run_rule(sample, no_hidden_unused_parameter())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with(
        "Expected an external function to pass, as its other code needs the parameter",
      )
    }),
    it("accepts a parameter that the definition for another target uses", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn show_time() -> String {",
            "  read_clock(\"UTC\")",
            "}",
            "",
            "@target(erlang)",
            "fn read_clock(zone: String) -> String {",
            "  zone",
            "}",
            "",
            "@target(javascript)",
            "fn read_clock(_zone: String) -> String {",
            "  \"now\"",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_hidden_unused_parameter())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with(
        "Expected a parameter of a function for each target to pass",
      )
    }),
  ])
}
