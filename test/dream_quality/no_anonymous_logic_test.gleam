//// The rule Lint.NoAnonymousLogic: the body of an anonymous function is one call.

import dream_quality
import dream_quality/rules/code.{no_anonymous_logic}
import dream_quality/sample.{create_expected_problem, run_rule}
import dream_test/matchers.{or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/snapshots
import matchers/have_problems.{have_problems}

pub fn tests() -> TestSuite {
  describe("Lint.NoAnonymousLogic", [
    it("reports an anonymous function that computes a value", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn format_labels(ids: List(Int)) -> List(String) {",
            "  map(ids, fn(id) { \"#\" <> to_string(id) })",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_anonymous_logic())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "fn(id)",
          message: "this anonymous function does more than one call: move its body into a named function, and pass that function",
        ),
      ])
      |> or_fail_with(
        "Expected the logic in the anonymous function to be reported",
      )
    }),
    it("reports an anonymous function with two steps", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn start_counter(limit: Int) -> Pid {",
            "  spawn(fn() {",
            "    let doubled = limit * 2",
            "    send_count(doubled)",
            "  })",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_anonymous_logic())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "fn()",
          message: "this anonymous function does more than one call: move its body into a named function, and pass that function",
        ),
      ])
      |> or_fail_with("Expected two steps to be reported")
    }),
    it("reports an anonymous function that only gives a value", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: ["pub fn get_default() -> fn() -> Int {", "  fn() { 0 }", "}"],
        )

      // Act
      let problems = run_rule(sample, no_anonymous_logic())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "fn() { 0 }",
          message: "this anonymous function does more than one call: move its body into a named function, and pass that function",
        ),
      ])
      |> or_fail_with("Expected a body with no call to be reported")
    }),
    it("accepts one call to a named function", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn start_counter(result: Subject(Int), limit: Int) -> Pid {",
            "  spawn(fn() { send_count(result, limit) })",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_anonymous_logic())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected one call to pass")
    }),
    it("accepts one call through the name of a module", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn start_counter(limit: Int) -> Pid {",
            "  process.spawn(fn() { counter.send_count(limit) })",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_anonymous_logic())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected a qualified call to pass")
    }),
    it("accepts one call written as a pipe", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn clean_names(names: List(String)) -> List(String) {",
            "  map(names, fn(name) { name |> trim })",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_anonymous_logic())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected a pipe into one function to pass")
    }),
    it("accepts a call whose arguments hold calls", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn start_counter(limit: Int) -> Pid {",
            "  spawn(fn() { send_count(double(limit)) })",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_anonymous_logic())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected only the shape of the body to count")
    }),
    it("accepts use, which is not an anonymous function", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn load_receipt(id: Int) -> Result(Receipt, Nil) {",
            "  use order <- try(load_order(id))",
            "  let total = order.total * 2",
            "  Ok(Receipt(total))",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_anonymous_logic())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected use to pass")
    }),
  ])
}
