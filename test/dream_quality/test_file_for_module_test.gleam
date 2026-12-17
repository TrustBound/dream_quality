//// The rule Tests.TestFileForModule: each public module with a public function has a test file.

import dream_quality/rules/tests.{test_file_for_module}
import dream_quality/sample.{
  add_file, create_expected_problem, create_sample, run_rule, set_path,
}
import dream_test/matchers.{or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import matchers/have_problems.{have_problems}

pub fn tests() -> TestSuite {
  describe("Tests.TestFileForModule", [
    it("reports a module with no test file", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "src/shop/cart.gleam",
          source: "pub fn get_total() -> Int {\n  0\n}\n",
        )
        |> add_file(
          path: "test/shop/price_test.gleam",
          source: "pub fn tests() -> Int {\n  0\n}\n",
        )

      // Act
      let problems = run_rule(sample, test_file_for_module())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub fn get_total",
          message: "this module has a public function, and no test file test/shop/cart_test.gleam: add the tests of the module there",
        )
        |> set_path("src/shop/cart.gleam"),
      ])
      |> or_fail_with("Expected shop/cart to be reported")
    }),
    it("accepts a module with its test file", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "src/shop/cart.gleam",
          source: "pub fn get_total() -> Int {\n  0\n}\n",
        )
        |> add_file(
          path: "test/shop/cart_test.gleam",
          source: "pub fn tests() -> Int {\n  0\n}\n",
        )

      // Act
      let problems = run_rule(sample, test_file_for_module())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected the test file to count")
    }),
    it("accepts a module with only types", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "src/shop/cart.gleam",
          source: "pub type Cart {\n  Cart(total: Int)\n}\n",
        )
        |> add_file(
          path: "test/shop_test.gleam",
          source: "pub fn main() -> Int {\n  0\n}\n",
        )

      // Act
      let problems = run_rule(sample, test_file_for_module())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected a module with nothing to call to pass")
    }),
    it("accepts a hidden module", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "src/shop/internal/codec/price.gleam",
          source: "pub fn encode() -> Int {\n  0\n}\n",
        )
        |> add_file(
          path: "test/shop_test.gleam",
          source: "pub fn main() -> Int {\n  0\n}\n",
        )

      // Act
      let problems = run_rule(sample, test_file_for_module())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected a hidden module to pass")
    }),
    it("does not count a test file at another path", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "src/shop/cart.gleam",
          source: "pub fn get_total() -> Int {\n  0\n}\n",
        )
        |> add_file(
          path: "test/cart_test.gleam",
          source: "pub fn tests() -> Int {\n  0\n}\n",
        )

      // Act
      let problems = run_rule(sample, test_file_for_module())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub fn get_total",
          message: "this module has a public function, and no test file test/shop/cart_test.gleam: add the tests of the module there",
        )
        |> set_path("src/shop/cart.gleam"),
      ])
      |> or_fail_with("Expected the path of the module to count")
    }),
    it("accepts a module whose public functions are all internal", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "src/shop/cache.gleam",
          source: "@internal\npub fn reset_cache() -> Nil {\n  Nil\n}\n",
        )
        |> add_file(
          path: "test/shop_test.gleam",
          source: "pub fn main() -> Int {\n  0\n}\n",
        )

      // Act
      let problems = run_rule(sample, test_file_for_module())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected a module with only internal functions to pass")
    }),
  ])
}
