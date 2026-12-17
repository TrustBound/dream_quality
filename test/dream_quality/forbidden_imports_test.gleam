//// The rule Imports.Forbidden: the files import no forbidden module.

import dream_quality
import dream_quality/rules/modules.{forbidden_imports}
import dream_quality/sample.{create_expected_problem, run_rule}
import dream_test/matchers.{or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/snapshots
import matchers/have_problems.{have_problems}

pub fn tests() -> TestSuite {
  describe("Imports.Forbidden", [
    it("reports an import of a hidden module", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop/cart_test",
          kind: dream_quality.Test,
          lines: [
            "import shop/internal/codec/price",
            "",
            "pub fn tests() -> Int {",
            "  price.encode()",
            "}",
          ],
        )

      // Act
      let problems =
        run_rule(
          sample,
          forbidden_imports(modules: ["*/internal/**", "gleam/erlang/process"]),
        )

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "import shop/internal/codec/price",
          message: "this file imports shop/internal/codec/price, which your standards forbid here: use a module that it may import",
        ),
      ])
      |> or_fail_with("Expected the hidden module to be reported")
    }),
    it("reports an import of a listed module", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "import gleam/erlang/process",
            "",
            "pub fn wait() -> Nil {",
            "  process.sleep(1)",
            "}",
          ],
        )

      // Act
      let problems =
        run_rule(
          sample,
          forbidden_imports(modules: ["*/internal/**", "gleam/erlang/process"]),
        )

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "import gleam/erlang/process",
          message: "this file imports gleam/erlang/process, which your standards forbid here: use a module that it may import",
        ),
      ])
      |> or_fail_with("Expected the exact name to be reported")
    }),
    it("accepts a module whose name only starts like a listed one", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "import gleam/erlang/process_extra",
            "",
            "pub fn wait() -> Nil {",
            "  Nil",
            "}",
          ],
        )

      // Act
      let problems =
        run_rule(
          sample,
          forbidden_imports(modules: ["*/internal/**", "gleam/erlang/process"]),
        )

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected the whole name to be needed")
    }),
    it("reports the module internal itself, which Gleam also hides", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "import shop/internal",
            "",
            "pub fn wait() -> Nil {",
            "  Nil",
            "}",
          ],
        )

      // Act
      let problems =
        run_rule(
          sample,
          forbidden_imports(modules: ["*/internal/**", "gleam/erlang/process"]),
        )

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "import shop/internal",
          message: "this file imports shop/internal, which your standards forbid here: use a module that it may import",
        ),
      ])
      |> or_fail_with("Expected ** to match no part too")
    }),
    it("accepts a folder whose name only starts like internal", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "import shop/internals/codec",
            "",
            "pub fn wait() -> Nil {",
            "  Nil",
            "}",
          ],
        )

      // Act
      let problems =
        run_rule(
          sample,
          forbidden_imports(modules: ["*/internal/**", "gleam/erlang/process"]),
        )

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected the whole part to be needed")
    }),
  ])
}
