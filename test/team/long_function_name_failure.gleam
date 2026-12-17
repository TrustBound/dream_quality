import dream_quality/sample.{create_expected_problem, create_sample, run_rule}
import dream_test/matchers.{or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import matchers/have_problems.{have_problems}
import team/long_function_name.{long_function_name}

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
        create_expected_problem(
          at: "pub fn get_totals",
          message: "get_totals is too long",
        ),
      ])
      |> or_fail_with("Expected get_totals only")
    }),
  ])
}
