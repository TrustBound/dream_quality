//// The rule Modules.HiddenOutsideInternal reads the line internal_modules
//// of gleam.toml. The tests give it lines that look wrong and are not first:
//// the default line, patterns that it does not read, and modules that a
//// pattern does not hide for certain.

import dream_quality/rules/hidden_modules.{no_hidden_outside_internal}
import dream_quality/sample.{
  add_file, create_expected_problem, create_sample, run_rule,
}
import dream_test/matchers.{or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import matchers/have_problems.{have_problems}

pub fn tests() -> TestSuite {
  describe("modules that gleam.toml hides", [
    it("reports a pattern that hides a public module", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop\"\ninternal_modules = [\"shop/web\"]\n",
        )
        |> add_file(
          path: "src/shop/web.gleam",
          source: "pub fn get_total() -> Int {\n  1\n}\n",
        )

      // Act
      let problems = run_rule(sample, no_hidden_outside_internal())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "internal_modules = [\"shop/web\"]",
          message: "the pattern \"shop/web\" of internal_modules hides shop/web, which is not under shop/internal/: move the module under shop/internal/, and remove the pattern",
        ),
      ])
      |> or_fail_with(
        "Expected each module that a pattern hides outside internal",
      )
    }),
    it("reports a pattern with the name of the package as a variable", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop\"\ninternal_modules = [\"$PACKAGE/web/*\"]\n",
        )
        |> add_file(
          path: "src/shop/web/page.gleam",
          source: "pub fn get_total() -> Int {\n  1\n}\n",
        )

      // Act
      let problems = run_rule(sample, no_hidden_outside_internal())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "internal_modules = [\"$PACKAGE",
          message: "the pattern \"shop/web/*\" of internal_modules hides shop/web/page, which is not under shop/internal/: move the module under shop/internal/, and remove the pattern",
        ),
      ])
      |> or_fail_with(
        "Expected each module that a pattern hides outside internal",
      )
    }),
    it("reports each module that a star hides outside internal", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop\"\ninternal_modules = [\"shop/*\"]\n",
        )
        |> add_file(
          path: "src/shop/cart.gleam",
          source: "pub fn get_total() -> Int {\n  1\n}\n",
        )
        |> add_file(
          path: "src/shop/internal.gleam",
          source: "pub fn get_total() -> Int {\n  1\n}\n",
        )
        |> add_file(
          path: "src/shop/tax.gleam",
          source: "pub fn get_total() -> Int {\n  1\n}\n",
        )

      // Act
      let problems = run_rule(sample, no_hidden_outside_internal())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "internal_modules = [\"shop/*\"]",
          message: "the pattern \"shop/*\" of internal_modules hides shop/cart, which is not under shop/internal/: move the module under shop/internal/, and remove the pattern",
        ),
        create_expected_problem(
          at: "internal_modules = [\"shop/*\"]",
          message: "the pattern \"shop/*\" of internal_modules hides shop/tax, which is not under shop/internal/: move the module under shop/internal/, and remove the pattern",
        ),
      ])
      |> or_fail_with(
        "Expected each module that a pattern hides outside internal",
      )
    }),
    it("reports each pattern on its own line in a list over lines", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop\"\ninternal_modules = [\n  \"shop/internal/*\",\n  \"shop/web\",\n]\n",
        )
        |> add_file(
          path: "src/shop/web.gleam",
          source: "pub fn get_total() -> Int {\n  1\n}\n",
        )
        |> add_file(
          path: "src/shop/internal/codec.gleam",
          source: "pub fn get_total() -> Int {\n  1\n}\n",
        )

      // Act
      let problems = run_rule(sample, no_hidden_outside_internal())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "  \"shop/web\"",
          message: "the pattern \"shop/web\" of internal_modules hides shop/web, which is not under shop/internal/: move the module under shop/internal/, and remove the pattern",
        ),
      ])
      |> or_fail_with(
        "Expected each module that a pattern hides outside internal",
      )
    }),
    it("reports a pattern in single quotes", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop\"\ninternal_modules = ['shop/web']\n",
        )
        |> add_file(
          path: "src/shop/web.gleam",
          source: "pub fn get_total() -> Int {\n  1\n}\n",
        )

      // Act
      let problems = run_rule(sample, no_hidden_outside_internal())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "internal_modules = ['shop/web']",
          message: "the pattern \"shop/web\" of internal_modules hides shop/web, which is not under shop/internal/: move the module under shop/internal/, and remove the pattern",
        ),
      ])
      |> or_fail_with(
        "Expected each module that a pattern hides outside internal",
      )
    }),
    it("reports a module whose name only starts with internal", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop\"\ninternal_modules = [\"shop/internal_tools\"]\n",
        )
        |> add_file(
          path: "src/shop/internal_tools.gleam",
          source: "pub fn get_total() -> Int {\n  1\n}\n",
        )

      // Act
      let problems = run_rule(sample, no_hidden_outside_internal())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "internal_modules = [\"shop/internal_tools\"]",
          message: "the pattern \"shop/internal_tools\" of internal_modules hides shop/internal_tools, which is not under shop/internal/: move the module under shop/internal/, and remove the pattern",
        ),
      ])
      |> or_fail_with(
        "Expected each module that a pattern hides outside internal",
      )
    }),
    it("reports a module under the internal folder of another name", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop\"\ninternal_modules = [\"cart/internal/*\"]\n",
        )
        |> add_file(
          path: "src/cart/internal/codec.gleam",
          source: "pub fn get_total() -> Int {\n  1\n}\n",
        )

      // Act
      let problems = run_rule(sample, no_hidden_outside_internal())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "internal_modules = [\"cart/internal/*\"]",
          message: "the pattern \"cart/internal/*\" of internal_modules hides cart/internal/codec, which is not under shop/internal/: move the module under shop/internal/, and remove the pattern",
        ),
      ])
      |> or_fail_with(
        "Expected each module that a pattern hides outside internal",
      )
    }),
    it("reports the modules in folders below a double star", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop\"\ninternal_modules = [\"shop/web/**\"]\n",
        )
        |> add_file(
          path: "src/shop/web/page.gleam",
          source: "pub fn get_total() -> Int {\n  1\n}\n",
        )
        |> add_file(
          path: "src/shop/web/form/field.gleam",
          source: "pub fn get_total() -> Int {\n  1\n}\n",
        )

      // Act
      let problems = run_rule(sample, no_hidden_outside_internal())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "internal_modules = [\"shop/web/**\"]",
          message: "the pattern \"shop/web/**\" of internal_modules hides shop/web/form/field, which is not under shop/internal/: move the module under shop/internal/, and remove the pattern",
        ),
        create_expected_problem(
          at: "internal_modules = [\"shop/web/**\"]",
          message: "the pattern \"shop/web/**\" of internal_modules hides shop/web/page, which is not under shop/internal/: move the module under shop/internal/, and remove the pattern",
        ),
      ])
      |> or_fail_with(
        "Expected each module that a pattern hides outside internal",
      )
    }),
    it(
      "passes the folder itself for a pattern that ends in a double star",
      fn() {
        // Arrange
        let sample =
          create_sample(
            path: "gleam.toml",
            source: "name = \"shop\"\ninternal_modules = [\"shop/web/**\"]\n",
          )
          |> add_file(
            path: "src/shop/web.gleam",
            source: "pub fn get_total() -> Int {\n  1\n}\n",
          )

        // Act
        let problems = run_rule(sample, no_hidden_outside_internal())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with(
          "Expected each module that a pattern hides outside internal",
        )
      },
    ),
    it("passes the line that Gleam uses with no line", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop\"\ninternal_modules = [\"$PACKAGE/internal\", \"$PACKAGE/internal/*\"]\n",
        )
        |> add_file(
          path: "src/shop.gleam",
          source: "pub fn get_total() -> Int {\n  1\n}\n",
        )
        |> add_file(
          path: "src/shop/internal.gleam",
          source: "pub fn get_total() -> Int {\n  1\n}\n",
        )
        |> add_file(
          path: "src/shop/internal/codec.gleam",
          source: "pub fn get_total() -> Int {\n  1\n}\n",
        )

      // Act
      let problems = run_rule(sample, no_hidden_outside_internal())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with(
        "Expected each module that a pattern hides outside internal",
      )
    }),
    it("passes a package with no line", fn() {
      // Arrange
      let sample =
        create_sample(path: "gleam.toml", source: "name = \"shop\"\n")
        |> add_file(
          path: "src/shop/web.gleam",
          source: "pub fn get_total() -> Int {\n  1\n}\n",
        )

      // Act
      let problems = run_rule(sample, no_hidden_outside_internal())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with(
        "Expected each module that a pattern hides outside internal",
      )
    }),
    it(
      "passes a module two folders down for a star, which the rule does not claim",
      fn() {
        // Arrange
        let sample =
          create_sample(
            path: "gleam.toml",
            source: "name = \"shop\"\ninternal_modules = [\"shop/*\"]\n",
          )
          |> add_file(
            path: "src/shop/web/page.gleam",
            source: "pub fn get_total() -> Int {\n  1\n}\n",
          )

        // Act
        let problems = run_rule(sample, no_hidden_outside_internal())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with(
          "Expected each module that a pattern hides outside internal",
        )
      },
    ),
    it("passes a pattern with a question mark", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop\"\ninternal_modules = [\"shop/we?\"]\n",
        )
        |> add_file(
          path: "src/shop/web.gleam",
          source: "pub fn get_total() -> Int {\n  1\n}\n",
        )

      // Act
      let problems = run_rule(sample, no_hidden_outside_internal())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with(
        "Expected each module that a pattern hides outside internal",
      )
    }),
    it("passes a pattern with a class of characters", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop\"\ninternal_modules = [\"shop/[w]eb\"]\n",
        )
        |> add_file(
          path: "src/shop/web.gleam",
          source: "pub fn get_total() -> Int {\n  1\n}\n",
        )

      // Act
      let problems = run_rule(sample, no_hidden_outside_internal())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with(
        "Expected each module that a pattern hides outside internal",
      )
    }),
    it("passes a pattern with choices", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop\"\ninternal_modules = [\"shop/{web,cart}\"]\n",
        )
        |> add_file(
          path: "src/shop/web.gleam",
          source: "pub fn get_total() -> Int {\n  1\n}\n",
        )

      // Act
      let problems = run_rule(sample, no_hidden_outside_internal())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with(
        "Expected each module that a pattern hides outside internal",
      )
    }),
    it("passes a pattern with a negation", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop\"\ninternal_modules = [\"!shop/web\"]\n",
        )
        |> add_file(
          path: "src/shop/web.gleam",
          source: "pub fn get_total() -> Int {\n  1\n}\n",
        )

      // Act
      let problems = run_rule(sample, no_hidden_outside_internal())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with(
        "Expected each module that a pattern hides outside internal",
      )
    }),
    it("passes a module of the tests", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop\"\ninternal_modules = [\"shop/web\"]\n",
        )
        |> add_file(
          path: "test/shop/web.gleam",
          source: "pub fn get_total() -> Int {\n  1\n}\n",
        )

      // Act
      let problems = run_rule(sample, no_hidden_outside_internal())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with(
        "Expected each module that a pattern hides outside internal",
      )
    }),
    it("passes a pattern that names no module", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop\"\ninternal_modules = [\"shop/web\"]\n",
        )
        |> add_file(
          path: "src/shop/cart.gleam",
          source: "pub fn get_total() -> Int {\n  1\n}\n",
        )

      // Act
      let problems = run_rule(sample, no_hidden_outside_internal())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with(
        "Expected each module that a pattern hides outside internal",
      )
    }),
    it("reports a file that is no valid TOML, which it cannot check", fn() {
      // Arrange
      let sample =
        create_sample(path: "gleam.toml", source: "name \"shop\"\n")
        |> add_file(
          path: "src/shop/web.gleam",
          source: "pub fn get_total() -> Int {\n  1\n}\n",
        )

      // Act
      let problems = run_rule(sample, no_hidden_outside_internal())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "name \"shop\"",
          message: "the rule cannot read gleam.toml, so it cannot check it: found \" where = must be",
        ),
      ])
      |> or_fail_with(
        "Expected each module that a pattern hides outside internal",
      )
    }),
    it("reports a key that is there two times, which it cannot check", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop\"\nname = \"cart\"\n",
        )
        |> add_file(
          path: "src/shop/web.gleam",
          source: "pub fn get_total() -> Int {\n  1\n}\n",
        )

      // Act
      let problems = run_rule(sample, no_hidden_outside_internal())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "name = \"shop\"",
          message: "the rule cannot read gleam.toml, so it cannot check it: the key name is there two times",
        ),
      ])
      |> or_fail_with(
        "Expected each module that a pattern hides outside internal",
      )
    }),
    it("reports a gleam.toml with no name, whose patterns it cannot read", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "internal_modules = [\"$PACKAGE/web\"]\n",
        )
        |> add_file(
          path: "src/shop/web.gleam",
          source: "pub fn get_total() -> Int {\n  1\n}\n",
        )

      // Act
      let problems = run_rule(sample, no_hidden_outside_internal())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "internal_modules = [\"$PACKAGE/web\"]",
          message: "the rule cannot read gleam.toml, so it cannot check it: gleam.toml has no value at name",
        ),
      ])
      |> or_fail_with("Expected the missing name, not a package with no name")
    }),
    it("reports internal_modules that is not a list", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop\"\ninternal_modules = \"shop/web\"\n",
        )
        |> add_file(
          path: "src/shop/web.gleam",
          source: "pub fn get_total() -> Int {\n  1\n}\n",
        )

      // Act
      let problems = run_rule(sample, no_hidden_outside_internal())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "name = \"shop\"",
          message: "the rule cannot read gleam.toml, so it cannot check it: the value of internal_modules in gleam.toml is String where Array must be",
        ),
      ])
      |> or_fail_with("Expected the value of another type, not an empty list")
    }),
    it("reports a pattern of internal_modules that is not a text", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop\"\ninternal_modules = [\"shop/web\", 1]\n",
        )
        |> add_file(
          path: "src/shop/web.gleam",
          source: "pub fn get_total() -> Int {\n  1\n}\n",
        )

      // Act
      let problems = run_rule(sample, no_hidden_outside_internal())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "name = \"shop\"",
          message: "the rule cannot read gleam.toml, so it cannot check it: the value of internal_modules in gleam.toml is Int where String must be",
        ),
      ])
      |> or_fail_with(
        "Expected the pattern of another type, not a pattern that is left out",
      )
    }),
  ])
}
