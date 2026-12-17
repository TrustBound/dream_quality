//// The rule Modules.Order: the parts of a file come in the agreed order.

import dream_quality
import dream_quality/rules/modules.{
  Constants, Imports, PrivateFunctions, PublicFunctions, Types, order_in_file,
}
import dream_quality/sample.{create_expected_problem, run_rule}
import dream_test/matchers.{or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/snapshots
import matchers/have_problems.{have_problems}

pub fn tests() -> TestSuite {
  describe("Modules.Order", [
    it("reports a type after a function", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn get_total() -> Int {",
            "  0",
            "}",
            "",
            "pub type Cart {",
            "  Cart(total: Int)",
            "}",
          ],
        )

      // Act
      let problems =
        run_rule(
          sample,
          order_in_file(order: [
            Imports,
            Types,
            PublicFunctions,
            PrivateFunctions,
          ]),
        )

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub type Cart",
          message: "this is a type, and it comes after a public function at line 1: move it up, to the other parts of its kind",
        ),
      ])
      |> or_fail_with("Expected the type to be reported")
    }),
    it("reports a public function after a private one", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "fn add() -> Int {",
            "  0",
            "}",
            "",
            "pub fn get_total() -> Int {",
            "  0",
            "}",
          ],
        )

      // Act
      let problems =
        run_rule(
          sample,
          order_in_file(order: [
            Imports,
            Types,
            PublicFunctions,
            PrivateFunctions,
          ]),
        )

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub fn get_total",
          message: "this is a public function, and it comes after a private function at line 1: move it up, to the other parts of its kind",
        ),
      ])
      |> or_fail_with("Expected the public function to be reported")
    }),
    it("compares each part with the latest part before it", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "import gleam/int",
            "",
            "fn add() -> Int {",
            "  0",
            "}",
            "",
            "pub type Cart {",
            "  Cart(total: Int)",
            "}",
          ],
        )

      // Act
      let problems =
        run_rule(
          sample,
          order_in_file(order: [
            Imports,
            Types,
            PublicFunctions,
            PrivateFunctions,
          ]),
        )

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub type Cart",
          message: "this is a type, and it comes after a private function at line 3: move it up, to the other parts of its kind",
        ),
      ])
      |> or_fail_with(
        "Expected the type to be compared with the private function",
      )
    }),
    it("accepts parts in the order", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "import gleam/int",
            "",
            "pub type Cart {",
            "  Cart(total: Int)",
            "}",
            "",
            "pub fn get_total() -> Int {",
            "  0",
            "}",
            "",
            "fn add() -> Int {",
            "  0",
            "}",
          ],
        )

      // Act
      let problems =
        run_rule(
          sample,
          order_in_file(order: [
            Imports,
            Types,
            PublicFunctions,
            PrivateFunctions,
          ]),
        )

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected the order to pass")
    }),
    it("accepts a part that is not on the list anywhere", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn get_total() -> Int {",
            "  0",
            "}",
            "",
            "const tax = 20",
          ],
        )

      // Act
      let problems =
        run_rule(
          sample,
          order_in_file(order: [
            Imports,
            Types,
            PublicFunctions,
            PrivateFunctions,
          ]),
        )

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with(
        "Expected a constant to pass, as the list has no place for it",
      )
    }),
    it("names each part in the message", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: ["pub type Total =", "  Int", "", "import gleam/int"],
        )

      // Act
      let problems =
        run_rule(
          sample,
          order_in_file(order: [
            Imports,
            Types,
            PublicFunctions,
            PrivateFunctions,
          ]),
        )

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "import gleam/int",
          message: "this is an import, and it comes after a type at line 1: move it up, to the other parts of its kind",
        ),
      ])
      |> or_fail_with("Expected an import after a type alias to be reported")
    }),
    it(
      "reports a constant after a function when the list has a place for it",
      fn() {
        // Arrange
        let sample =
          snapshots.create_kit_sample_with(
            name: "shop",
            kind: dream_quality.Source,
            lines: ["fn add() -> Int {", "  0", "}", "", "const tax = 20"],
          )

        // Act
        let problems =
          run_rule(sample, order_in_file(order: [Constants, PrivateFunctions]))

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "const tax",
            message: "this is a constant, and it comes after a private function at line 1: move it up, to the other parts of its kind",
          ),
        ])
        |> or_fail_with("Expected the constant to be reported")
      },
    ),
    it("accepts an internal function among the private functions", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "fn add_one(value: Int) -> Int {",
            "  value + 1",
            "}",
            "",
            "@internal",
            "pub fn reset_cache() -> Nil {",
            "  Nil",
            "}",
          ],
        )

      // Act
      let problems =
        run_rule(
          sample,
          order_in_file(order: [
            Imports,
            Types,
            PublicFunctions,
            PrivateFunctions,
          ]),
        )

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected an internal function to be anywhere")
    }),
  ])
}
