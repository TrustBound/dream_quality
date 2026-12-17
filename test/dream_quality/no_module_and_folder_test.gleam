//// The rule Modules.NoModuleAndFolder: no name is both a public module and a public folder.

import dream_quality/rules/modules.{no_module_and_folder}
import dream_quality/sample.{
  add_file, create_expected_problem, create_sample, run_rule, set_path,
}
import dream_test/matchers.{or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import matchers/have_problems.{have_problems}

pub fn tests() -> TestSuite {
  describe("Modules.NoModuleAndFolder", [
    it("reports a module that is also a folder", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "src/shop/http.gleam",
          source: "pub fn send() -> Int {\n  0\n}\n",
        )
        |> add_file(
          path: "src/shop/http/client.gleam",
          source: "pub fn create() -> Int {\n  0\n}\n",
        )

      // Act
      let problems = run_rule(sample, no_module_and_folder())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub fn send",
          message: "shop/http is a public module, and shop/http/ is a folder of public modules: give the module or the folder another name",
        )
        |> set_path("src/shop/http.gleam"),
      ])
      |> or_fail_with("Expected shop/http to be reported")
    }),
    it("accepts the main module and its folder", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "src/shop.gleam",
          source: "pub fn send() -> Int {\n  0\n}\n",
        )
        |> add_file(
          path: "src/shop/http.gleam",
          source: "pub fn create() -> Int {\n  0\n}\n",
        )

      // Act
      let problems = run_rule(sample, no_module_and_folder())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected the main module to pass")
    }),
    it("accepts a module whose folder only holds hidden modules", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "src/shop/http.gleam",
          source: "pub fn send() -> Int {\n  0\n}\n",
        )
        |> add_file(
          path: "src/shop/internal/http/codec.gleam",
          source: "pub fn create() -> Int {\n  0\n}\n",
        )

      // Act
      let problems = run_rule(sample, no_module_and_folder())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected a hidden folder to pass")
    }),
    it("accepts a module and a folder whose names only start the same", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "src/shop/http.gleam",
          source: "pub fn send() -> Int {\n  0\n}\n",
        )
        |> add_file(
          path: "src/shop/https/client.gleam",
          source: "pub fn create() -> Int {\n  0\n}\n",
        )

      // Act
      let problems = run_rule(sample, no_module_and_folder())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected the whole name to be needed")
    }),
  ])
}
