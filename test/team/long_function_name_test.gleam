import dream_quality/sample.{create_expected_problem, create_sample, run_rule}
import dream_test/matchers.{or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import matchers/have_problems.{have_problems}
import team/long_function_name.{long_function_name}

const message = "shorten the function name"

pub fn tests() -> TestSuite {
  describe("Team.LongFunctionName", [
    it("reports a public name one character past the limit", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "src/shop/cart.gleam",
          source: "pub fn get_total() { 1 }\npub fn get_totals() { 2 }\n",
        )

      // Act
      let run = sample |> run_rule(long_function_name(max_length: 9))

      // Assert
      run
      |> should
      |> have_problems([
        create_expected_problem(at: "pub fn get_totals", message:),
      ])
      |> or_fail_with("Expected get_totals only")
    }),
    it("passes a private name of any length", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "src/shop/cart.gleam",
          source: "fn get_the_total_of_the_whole_cart() { 1 }\n",
        )

      // Act
      let run = sample |> run_rule(long_function_name(max_length: 9))

      // Assert
      run
      |> should
      |> have_problems([])
      |> or_fail_with("Expected no problem for a private function")
    }),
    it("passes a name at the limit", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "src/shop/cart.gleam",
          source: "pub fn get_total() { 1 }\n",
        )

      // Act
      let run = sample |> run_rule(long_function_name(max_length: 9))

      // Assert
      run
      |> should
      |> have_problems([])
      |> or_fail_with("Expected get_total, with 9 characters, to pass")
    }),
    it("lets a nolint comment cover a name, with its reason", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "src/shop/cart.gleam",
          source: "// nolint:Team.LongFunctionName -- callers outside use this name\npub fn get_totals() { 2 }\n",
        )

      // Act
      let run = sample |> run_rule(long_function_name(max_length: 9))

      // Assert
      run
      |> should
      |> have_problems([])
      |> or_fail_with("Expected the comment to cover the name")
    }),
  ])
}
