//// The rule Lint.NoCopiedFunction: no two functions have the same types and the same body.

import dream_quality
import dream_quality/rules/code.{no_copied_function}
import dream_quality/sample.{create_expected_problem, run_rule}
import dream_test/matchers.{or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/snapshots
import matchers/have_problems.{have_problems}

pub fn tests() -> TestSuite {
  describe("Lint.NoCopiedFunction", [
    it("reports a copy with other names for the parameters", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn get_total(order: Order, rate: Int) -> Int {",
            "  order.price + order.price * rate / 100",
            "}",
            "",
            "pub fn get_sum(cart: Order, tax: Int) -> Int {",
            "  cart.price + cart.price * tax / 100",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_copied_function())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub fn get_sum",
          message: "get_sum has the same parameter types, result type and body as get_total at line 1: keep one of them",
        ),
      ])
      |> or_fail_with("Expected the second function to be reported")
    }),
    it("accepts two bodies that call different functions", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn load_user(id: Int) -> Result(User, Nil) {",
            "  find_user(id)",
            "}",
            "",
            "pub fn load_admin(id: Int) -> Result(User, Nil) {",
            "  find_admin(id)",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_copied_function())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with(
        "Expected other functions in the body to make the bodies differ",
      )
    }),
    it("accepts the same body with other parameter types", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn get_price(order: Order) -> Int {",
            "  order.price",
            "}",
            "",
            "pub fn get_cost(item: Item) -> Int {",
            "  item.price",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_copied_function())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected other types to make the functions differ")
    }),
    it("accepts the same body with other labels in a call", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn create_order(id: Int) -> Order {",
            "  Order(id: id, paid: False)",
            "}",
            "",
            "pub fn create_cart(id: Int) -> Order {",
            "  Order(cart: id, paid: False)",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_copied_function())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected a label to stay a label")
    }),
    it("accepts functions with no type on a parameter", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn get_price(order) -> Int {",
            "  order.price",
            "}",
            "",
            "pub fn get_cost(order) -> Int {",
            "  order.price",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_copied_function())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with(
        "Expected the rule to compare only functions with each type",
      )
    }),
    it("accepts the same field of another value", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn get_price(order: Order, other: Order) -> Int {",
            "  order.price",
            "}",
            "",
            "pub fn get_other_price(order: Order, other: Order) -> Int {",
            "  other.price",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_copied_function())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected the place of each parameter to count")
    }),
    it("reports a copy whose body starts with a let", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn get_total(price: Int) -> Int {",
            "  let tax = price / 5",
            "  price + tax",
            "}",
            "",
            "pub fn get_sum(cost: Int) -> Int {",
            "  let tax = cost / 5",
            "  cost + tax",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_copied_function())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub fn get_sum",
          message: "get_sum has the same parameter types, result type and body as get_total at line 1: keep one of them",
        ),
      ])
      |> or_fail_with("Expected a body with a let to be compared")
    }),
    it("accepts an external function with the same Gleam body", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn get_size(items: List(Int)) -> Int {",
            "  0",
            "}",
            "",
            "@external(erlang, \"erlang\", \"length\")",
            "pub fn get_length(items: List(Int)) -> Int {",
            "  0",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_copied_function())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with(
        "Expected an external function to pass, as it runs other code",
      )
    }),
    it("accepts two functions whose bodies are only todo", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "fn load_invoice(id: Int) -> Nil {",
            "  todo",
            "}",
            "",
            "fn approve_invoice(id: Int) -> Nil {",
            "  todo",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_copied_function())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected a body of only todo to hold no code to copy")
    }),
    it(
      "accepts two functions whose bodies are only todo with the same text",
      fn() {
        // Arrange
        let sample =
          snapshots.create_kit_sample_with(
            name: "shop",
            kind: dream_quality.Source,
            lines: [
              "fn load_invoice(id: Int) -> Nil {",
              "  todo as \"later\"",
              "}",
              "",
              "fn approve_invoice(id: Int) -> Nil {",
              "  todo as \"later\"",
              "}",
            ],
          )

        // Act
        let problems = run_rule(sample, no_copied_function())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected a todo with a text to hold no code to copy")
      },
    ),
    it("reports a copy with a todo after other code", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "fn load_invoice(id: Int) -> Nil {",
            "  log(id)",
            "  todo",
            "}",
            "",
            "fn approve_invoice(id: Int) -> Nil {",
            "  log(id)",
            "  todo",
            "}",
            "",
            "fn log(id: Int) -> Nil {",
            "  Nil",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_copied_function())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "fn approve_invoice",
          message: "approve_invoice has the same parameter types, result type and body as load_invoice at line 1: keep one of them",
        ),
      ])
      |> or_fail_with(
        "Expected a body with code before the todo to be compared",
      )
    }),
    it("accepts the same body in a definition for each target", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "@target(erlang)",
            "fn read_clock(zone: String) -> String {",
            "  zone <> \"!\"",
            "}",
            "",
            "@target(javascript)",
            "fn read_clock(zone: String) -> String {",
            "  zone <> \"!\"",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_copied_function())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected a function for each target to be no copy")
    }),
  ])
}
