//// The tests of the module dream_quality/rules/docs: one group for each
//// of its rules.

import dream_quality.{Source, Test}
import dream_quality/rules/docs.{
  constant_doc, constructor_doc, function_doc, function_example, module_doc,
  type_doc,
}
import dream_quality/sample.{
  add_file, create_expected_problem, create_sample, run_rule, set_path,
}
import dream_test/matchers.{or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, group, it}
import fixtures/snapshots.{create_kit_sample_with}
import matchers/have_problems.{have_problems}

pub fn tests() -> TestSuite {
  describe("dream_quality/rules/docs", [
    // The rule Docs.ConstantDoc: each public constant in `src` has a doc comment.
    group("Docs.ConstantDoc", [
      it(
        "says that it cannot place a module beside a pattern that it does not read",
        fn() {
          // Arrange
          let sample =
            create_sample(
              path: "src/shop/cart.gleam",
              source: "pub const limit = 1\n",
            )
            |> add_file(
              path: "gleam.toml",
              source: "name = \"shop\"\ninternal_modules = [\"shop/[ab]*\"]\n",
            )

          // Act
          let problems = run_rule(sample, constant_doc())

          // Assert
          problems
          |> should
          |> have_problems([
            create_expected_problem(
              at: "internal_modules",
              message: "the rule cannot tell whether shop/cart is hidden, because it does not read the pattern \"shop/[ab]*\" of internal_modules: write each pattern with folder names, * and **, where ** stands for whole folders",
            )
            |> set_path("gleam.toml"),
          ])
          |> or_fail_with("Expected one finding on the pattern")
        },
      ),
      it("follows the internal_modules of gleam.toml", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "src/shop/private/price.gleam",
            source: "pub const limit = 1\n",
          )
          |> add_file(
            path: "src/shop/internal/price.gleam",
            source: "pub const limit = 1\n",
          )
          |> add_file(
            path: "gleam.toml",
            source: "name = \"shop\"\ninternal_modules = [\"$PACKAGE/private/*\"]\n",
          )

        // Act
        let problems = run_rule(sample, constant_doc())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub const limit",
            message: "the public constant limit has no doc comment: add one that says what it is",
          )
          |> set_path("src/shop/internal/price.gleam"),
        ])
        |> or_fail_with(
          "Expected only the module that gleam.toml leaves public",
        )
      }),
      it("reports a public constant with no doc comment", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub const tax_rate = 20",
          ])
          |> add_file(path: "gleam.toml", source: "name = \"shop\"\n")

        // Act
        let problems = run_rule(sample, constant_doc())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub const tax_rate",
            message: "the public constant tax_rate has no doc comment: add one that says what it is",
          ),
        ])
        |> or_fail_with("Expected the constant to be reported")
      }),
      it("accepts a constant with a doc comment", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "/// The tax in percent.",
            "pub const tax_rate = 20",
          ])
          |> add_file(path: "gleam.toml", source: "name = \"shop\"\n")

        // Act
        let problems = run_rule(sample, constant_doc())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected a doc comment to pass")
      }),
      it("accepts a private constant", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "const tax_rate = 20",
          ])
          |> add_file(path: "gleam.toml", source: "name = \"shop\"\n")

        // Act
        let problems = run_rule(sample, constant_doc())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected a private constant to pass")
      }),
      it("accepts an internal public constant with no doc comment", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "@internal",
            "pub const limit = 10",
          ])
          |> add_file(path: "gleam.toml", source: "name = \"shop\"\n")

        // Act
        let problems = run_rule(sample, constant_doc())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected an internal constant to pass")
      }),
      it(
        "accepts one doc comment for a constant with a definition for each target",
        fn() {
          // Arrange
          let sample =
            create_kit_sample_with(name: "shop", kind: Source, lines: [
              "/// The most items.",
              "@target(erlang)",
              "pub const limit = 10",
              "",
              "@target(javascript)",
              "pub const limit = 20",
            ])
            |> add_file(path: "gleam.toml", source: "name = \"shop\"\n")

          // Act
          let problems = run_rule(sample, constant_doc())

          // Assert
          problems
          |> should
          |> have_problems([])
          |> or_fail_with("Expected one doc comment for both targets to pass")
        },
      ),
      it(
        "reports a constant with a definition for each target and no doc comment once",
        fn() {
          // Arrange
          let sample =
            create_kit_sample_with(name: "shop", kind: Source, lines: [
              "@target(erlang)",
              "pub const limit = 10",
              "",
              "@target(javascript)",
              "pub const limit = 20",
            ])
            |> add_file(path: "gleam.toml", source: "name = \"shop\"\n")

          // Act
          let problems = run_rule(sample, constant_doc())

          // Assert
          problems
          |> should
          |> have_problems([
            create_expected_problem(
              at: "pub const limit = 10",
              message: "the public constant limit has no doc comment: add one that says what it is",
            ),
          ])
          |> or_fail_with("Expected one problem for both definitions")
        },
      ),
    ]),
    // The rule Docs.ConstructorDoc: each constructor of a public type in `src` has a doc comment.
    group("Docs.ConstructorDoc", [
      it(
        "says that it cannot place a module beside a pattern that it does not read",
        fn() {
          // Arrange
          let sample =
            create_sample(
              path: "src/shop/cart.gleam",
              source: "/// A cart.\npub type Cart {\n  Cart\n}\n",
            )
            |> add_file(
              path: "gleam.toml",
              source: "name = \"shop\"\ninternal_modules = [\"shop/[ab]*\"]\n",
            )

          // Act
          let problems = run_rule(sample, constructor_doc())

          // Assert
          problems
          |> should
          |> have_problems([
            create_expected_problem(
              at: "internal_modules",
              message: "the rule cannot tell whether shop/cart is hidden, because it does not read the pattern \"shop/[ab]*\" of internal_modules: write each pattern with folder names, * and **, where ** stands for whole folders",
            )
            |> set_path("gleam.toml"),
          ])
          |> or_fail_with("Expected one finding on the pattern")
        },
      ),
      it("follows the internal_modules of gleam.toml", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "src/shop/private/price.gleam",
            source: "/// A cart.\npub type Cart {\n  Cart\n}\n",
          )
          |> add_file(
            path: "src/shop/internal/price.gleam",
            source: "/// A cart.\npub type Cart {\n  Cart\n}\n",
          )
          |> add_file(
            path: "gleam.toml",
            source: "name = \"shop\"\ninternal_modules = [\"$PACKAGE/private/*\"]\n",
          )

        // Act
        let problems = run_rule(sample, constructor_doc())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub type Cart",
            message: "the constructor Cart has no doc comment: add one that says when it is used",
          )
          |> set_path("src/shop/internal/price.gleam"),
        ])
        |> or_fail_with(
          "Expected only the module that gleam.toml leaves public",
        )
      }),
      it("reports each constructor with no doc comment", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "/// A state of an order.",
            "pub type State {",
            "  /// Not paid yet.",
            "  Open",
            "  Paid(on: String)",
            "  Sent",
            "}",
          ])
          |> add_file(path: "gleam.toml", source: "name = \"shop\"\n")

        // Act
        let problems = run_rule(sample, constructor_doc())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub type State",
            message: "the constructor Paid has no doc comment: add one that says when it is used",
          ),
          create_expected_problem(
            at: "pub type State",
            message: "the constructor Sent has no doc comment: add one that says when it is used",
          ),
        ])
        |> or_fail_with("Expected Paid and Sent to be reported")
      }),
      it("does not count the doc comment of a field for its constructor", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "/// A cart.",
            "pub type Cart {",
            "  Cart(",
            "    /// The total in cents.",
            "    total: Int,",
            "  )",
            "}",
          ])
          |> add_file(path: "gleam.toml", source: "name = \"shop\"\n")

        // Act
        let problems = run_rule(sample, constructor_doc())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub type Cart",
            message: "the constructor Cart has no doc comment: add one that says when it is used",
          ),
        ])
        |> or_fail_with(
          "Expected a comment inside the constructor to count for the field",
        )
      }),
      it("does not count a constructor in the type of a field", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "/// A cart.",
            "pub type Cart {",
            "  /// A cart.",
            "  Cart(items: List(Item), state: Option(State))",
            "}",
          ])
          |> add_file(path: "gleam.toml", source: "name = \"shop\"\n")

        // Act
        let problems = run_rule(sample, constructor_doc())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the types of fields not to be constructors")
      }),
      it("accepts an opaque type", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "/// A cart.",
            "pub opaque type Cart {",
            "  Cart(total: Int)",
            "}",
          ])
          |> add_file(path: "gleam.toml", source: "name = \"shop\"\n")

        // Act
        let problems = run_rule(sample, constructor_doc())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with(
          "Expected an opaque type to pass, as nobody sees its constructors",
        )
      }),
      it("accepts a type with no constructors", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "/// A handle of the system.",
            "pub type Handle",
          ])
          |> add_file(path: "gleam.toml", source: "name = \"shop\"\n")

        // Act
        let problems = run_rule(sample, constructor_doc())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected a type with no constructors to pass")
      }),
      it("accepts the constructors of an internal public type", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "/// The cache.",
            "@internal",
            "pub type Cache {",
            "  Cache(size: Int)",
            "}",
          ])
          |> add_file(path: "gleam.toml", source: "name = \"shop\"\n")

        // Act
        let problems = run_rule(sample, constructor_doc())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the constructors of an internal type to pass")
      }),
    ]),
    // The rule Docs.FunctionDoc: each public function in `src` has a doc comment.
    group("Docs.FunctionDoc", [
      it("says that it cannot place a module beside a pattern with ?", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "src/shop/cart.gleam",
            source: "pub fn get_one() -> Int {\n  1\n}\n",
          )
          |> add_file(
            path: "gleam.toml",
            source: "name = \"shop\"\ninternal_modules = [\"shop/car?\"]\n",
          )

        // Act
        let problems = run_rule(sample, function_doc())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "internal_modules",
            message: "the rule cannot tell whether shop/cart is hidden, because it does not read the pattern \"shop/car?\" of internal_modules: write each pattern with folder names, * and **, where ** stands for whole folders",
          )
          |> set_path("gleam.toml"),
        ])
        |> or_fail_with("Expected one finding on the pattern")
      }),
      it("says that it cannot place a module beside a pattern with [", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "src/shop/cart.gleam",
            source: "pub fn get_one() -> Int {\n  1\n}\n",
          )
          |> add_file(
            path: "gleam.toml",
            source: "name = \"shop\"\ninternal_modules = [\"shop/[ab]*\"]\n",
          )

        // Act
        let problems = run_rule(sample, function_doc())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "internal_modules",
            message: "the rule cannot tell whether shop/cart is hidden, because it does not read the pattern \"shop/[ab]*\" of internal_modules: write each pattern with folder names, * and **, where ** stands for whole folders",
          )
          |> set_path("gleam.toml"),
        ])
        |> or_fail_with("Expected one finding on the pattern")
      }),
      it("says that it cannot place a module beside a pattern with {", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "src/shop/cart.gleam",
            source: "pub fn get_one() -> Int {\n  1\n}\n",
          )
          |> add_file(
            path: "gleam.toml",
            source: "name = \"shop\"\ninternal_modules = [\"shop/{a,b}\"]\n",
          )

        // Act
        let problems = run_rule(sample, function_doc())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "internal_modules",
            message: "the rule cannot tell whether shop/cart is hidden, because it does not read the pattern \"shop/{a,b}\" of internal_modules: write each pattern with folder names, * and **, where ** stands for whole folders",
          )
          |> set_path("gleam.toml"),
        ])
        |> or_fail_with("Expected one finding on the pattern")
      }),
      it(
        "says that it cannot place a module beside a pattern with a backslash",
        fn() {
          // Arrange
          let sample =
            create_sample(
              path: "src/shop/cart.gleam",
              source: "pub fn get_one() -> Int {\n  1\n}\n",
            )
            |> add_file(
              path: "gleam.toml",
              source: "name = \"shop\"\ninternal_modules = [\"shop/a\\\\*\"]\n",
            )

          // Act
          let problems = run_rule(sample, function_doc())

          // Assert
          problems
          |> should
          |> have_problems([
            create_expected_problem(
              at: "internal_modules",
              message: "the rule cannot tell whether shop/cart is hidden, because it does not read the pattern \"shop/a\\*\" of internal_modules: write each pattern with folder names, * and **, where ** stands for whole folders",
            )
            |> set_path("gleam.toml"),
          ])
          |> or_fail_with("Expected one finding on the pattern")
        },
      ),
      it("says that it cannot place a module beside a pattern with !", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "src/shop/cart.gleam",
            source: "pub fn get_one() -> Int {\n  1\n}\n",
          )
          |> add_file(
            path: "gleam.toml",
            source: "name = \"shop\"\ninternal_modules = [\"shop/!a\"]\n",
          )

        // Act
        let problems = run_rule(sample, function_doc())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "internal_modules",
            message: "the rule cannot tell whether shop/cart is hidden, because it does not read the pattern \"shop/!a\" of internal_modules: write each pattern with folder names, * and **, where ** stands for whole folders",
          )
          |> set_path("gleam.toml"),
        ])
        |> or_fail_with("Expected one finding on the pattern")
      }),
      it(
        "says that it cannot place a module that a ** pattern matches only loosely",
        fn() {
          // Arrange
          let sample =
            create_sample(
              path: "src/shop/web/cart.gleam",
              source: "pub fn get_one() -> Int {\n  1\n}\n",
            )
            |> add_file(
              path: "gleam.toml",
              source: "name = \"shop\"\ninternal_modules = [\"shop/**cart\"]\n",
            )

          // Act
          let problems = run_rule(sample, function_doc())

          // Assert
          problems
          |> should
          |> have_problems([
            create_expected_problem(
              at: "internal_modules",
              message: "the rule cannot tell whether shop/web/cart is hidden, because it does not read the pattern \"shop/**cart\" of internal_modules: write each pattern with folder names, * and **, where ** stands for whole folders",
            )
            |> set_path("gleam.toml"),
          ])
          |> or_fail_with("Expected one finding on the loose pattern")
        },
      ),
      it(
        "keeps the answer of a readable pattern beside one that it does not read",
        fn() {
          // Arrange
          let sample =
            create_sample(
              path: "src/shop/private/price.gleam",
              source: "pub fn get_one() -> Int {\n  1\n}\n",
            )
            |> add_file(
              path: "src/shop/cart.gleam",
              source: "pub fn get_one() -> Int {\n  1\n}\n",
            )
            |> add_file(
              path: "gleam.toml",
              source: "name = \"shop\"\ninternal_modules = [\"shop/private/*\", \"shop/[ab]*\"]\n",
            )

          // Act
          let problems = run_rule(sample, function_doc())

          // Assert
          problems
          |> should
          |> have_problems([
            create_expected_problem(
              at: "internal_modules",
              message: "the rule cannot tell whether shop/cart is hidden, because it does not read the pattern \"shop/[ab]*\" of internal_modules: write each pattern with folder names, * and **, where ** stands for whole folders",
            )
            |> set_path("gleam.toml"),
          ])
          |> or_fail_with(
            "Expected the hidden module to stay out, and one finding for the other",
          )
        },
      ),
      it("gives one finding for all the modules that it cannot place", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "src/shop/cart.gleam",
            source: "pub fn get_one() -> Int {\n  1\n}\n",
          )
          |> add_file(
            path: "src/shop/order.gleam",
            source: "pub fn get_one() -> Int {\n  1\n}\n",
          )
          |> add_file(
            path: "gleam.toml",
            source: "name = \"shop\"\ninternal_modules = [\"shop/[ab]*\", \"shop/{c,d}\"]\n",
          )

        // Act
        let problems = run_rule(sample, function_doc())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "internal_modules",
            message: "the rule cannot tell whether shop/cart, shop/order are hidden, because it does not read the patterns \"shop/[ab]*\", \"shop/{c,d}\" of internal_modules: write each pattern with folder names, * and **, where ** stands for whole folders",
          )
          |> set_path("gleam.toml"),
        ])
        |> or_fail_with(
          "Expected one finding with both modules and both patterns",
        )
      }),
      it("says that it cannot place a module when gleam.toml is missing", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "src/shop/cart.gleam",
            source: "pub fn get_one() -> Int {\n  1\n}\n",
          )

        // Act
        let problems = run_rule(sample, function_doc())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn get_one",
            message: "the rule cannot tell whether shop/cart is hidden, because gleam.toml is missing: add the gleam.toml of the package",
          )
          |> set_path("src/shop/cart.gleam"),
        ])
        |> or_fail_with("Expected one finding on the module")
      }),
      it(
        "says that it cannot place a module when gleam.toml does not parse",
        fn() {
          // Arrange
          let sample =
            create_sample(
              path: "src/shop/cart.gleam",
              source: "pub fn get_one() -> Int {\n  1\n}\n",
            )
            |> add_file(path: "gleam.toml", source: "name = \n")

          // Act
          let problems = run_rule(sample, function_doc())

          // Assert
          problems
          |> should
          |> have_problems([
            create_expected_problem(
              at: "name",
              message: "the rule cannot read gleam.toml, so it cannot tell whether shop/cart is hidden: give the package a name, and write internal_modules as a list of texts",
            )
            |> set_path("gleam.toml"),
          ])
          |> or_fail_with("Expected one finding on gleam.toml")
        },
      ),
      it("follows the internal_modules of gleam.toml", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "src/shop/private/price.gleam",
            source: "pub fn get_one() -> Int {\n  1\n}\n",
          )
          |> add_file(
            path: "src/shop/internal/price.gleam",
            source: "pub fn get_one() -> Int {\n  1\n}\n",
          )
          |> add_file(
            path: "gleam.toml",
            source: "name = \"shop\"\ninternal_modules = [\"$PACKAGE/private/*\"]\n",
          )

        // Act
        let problems = run_rule(sample, function_doc())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn get_one",
            message: "the public function get_one has no doc comment: add one that says what it does and what it returns",
          )
          |> set_path("src/shop/internal/price.gleam"),
        ])
        |> or_fail_with(
          "Expected only the module that gleam.toml leaves public",
        )
      }),
      it("reports a public function with no doc comment", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "/// Gets one.",
            "pub fn get_one() -> Int {",
            "  1",
            "}",
            "",
            "pub fn get_two() -> Int {",
            "  2",
            "}",
          ])
          |> add_file(path: "gleam.toml", source: "name = \"shop\"\n")

        // Act
        let problems = run_rule(sample, function_doc())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn get_two",
            message: "the public function get_two has no doc comment: add one that says what it does and what it returns",
          ),
        ])
        |> or_fail_with("Expected get_two to be reported")
      }),
      it("does not take the comment of the function before for its own", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "/// Gets one.",
            "pub fn get_one() -> Int {",
            "  1",
            "}",
            "pub fn get_two() -> Int {",
            "  2",
            "}",
          ])
          |> add_file(path: "gleam.toml", source: "name = \"shop\"\n")

        // Act
        let problems = run_rule(sample, function_doc())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn get_two",
            message: "the public function get_two has no doc comment: add one that says what it does and what it returns",
          ),
        ])
        |> or_fail_with(
          "Expected the comment above get_one to count only for get_one",
        )
      }),
      it("does not count a plain comment", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "// Gets one.",
            "pub fn get_one() -> Int {",
            "  1",
            "}",
          ])
          |> add_file(path: "gleam.toml", source: "name = \"shop\"\n")

        // Act
        let problems = run_rule(sample, function_doc())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn get_one",
            message: "the public function get_one has no doc comment: add one that says what it does and what it returns",
          ),
        ])
        |> or_fail_with("Expected // to be no doc comment")
      }),
      it("accepts a doc comment above an attribute", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "/// Gets one.",
            "@deprecated(\"Use get_two\")",
            "pub fn get_one() -> Int {",
            "  1",
            "}",
          ])
          |> add_file(path: "gleam.toml", source: "name = \"shop\"\n")

        // Act
        let problems = run_rule(sample, function_doc())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the doc comment above the attribute to count")
      }),
      it("accepts a private function with no doc comment", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "fn get_one() -> Int {",
            "  1",
            "}",
          ])
          |> add_file(path: "gleam.toml", source: "name = \"shop\"\n")

        // Act
        let problems = run_rule(sample, function_doc())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected a private function to pass")
      }),
      it("accepts a hidden module", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(
            name: "shop/internal/codec/price",
            kind: Source,
            lines: ["pub fn get_one() -> Int {", "  1", "}"],
          )
          |> add_file(path: "gleam.toml", source: "name = \"shop\"\n")

        // Act
        let problems = run_rule(sample, function_doc())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected a hidden module to pass")
      }),
      it("finds the end of a type alias before the function", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "/// A total.",
            "pub type Total =",
            "  Int",
            "",
            "pub fn get_one() -> Total {",
            "  1",
            "}",
          ])
          |> add_file(path: "gleam.toml", source: "name = \"shop\"\n")

        // Act
        let problems = run_rule(sample, function_doc())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn get_one",
            message: "the public function get_one has no doc comment: add one that says what it does and what it returns",
          ),
        ])
        |> or_fail_with(
          "Expected the comment of the alias not to count for the function",
        )
      }),
      it("finds the end of an import before the function", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "/// Sums.",
            "import gleam/int",
            "",
            "pub fn get_one() -> Int {",
            "  int.add(1, 0)",
            "}",
          ])
          |> add_file(path: "gleam.toml", source: "name = \"shop\"\n")

        // Act
        let problems = run_rule(sample, function_doc())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn get_one",
            message: "the public function get_one has no doc comment: add one that says what it does and what it returns",
          ),
        ])
        |> or_fail_with(
          "Expected a comment before the import not to count for the function",
        )
      }),
      it("accepts an internal public function with no doc comment", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "@internal",
            "pub fn reset_cache() -> Nil {",
            "  Nil",
            "}",
          ])
          |> add_file(path: "gleam.toml", source: "name = \"shop\"\n")

        // Act
        let problems = run_rule(sample, function_doc())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected an internal function to pass")
      }),
      it(
        "accepts one doc comment for a function with a definition for each target",
        fn() {
          // Arrange
          let sample =
            create_kit_sample_with(name: "shop", kind: Source, lines: [
              "/// The time in the zone.",
              "@target(erlang)",
              "pub fn read_clock(zone: String) -> String {",
              "  zone",
              "}",
              "",
              "@target(javascript)",
              "pub fn read_clock(_zone: String) -> String {",
              "  \"now\"",
              "}",
            ])
            |> add_file(path: "gleam.toml", source: "name = \"shop\"\n")

          // Act
          let problems = run_rule(sample, function_doc())

          // Assert
          problems
          |> should
          |> have_problems([])
          |> or_fail_with("Expected one doc comment for both targets to pass")
        },
      ),
      it(
        "reports a function with a definition for each target and no doc comment once",
        fn() {
          // Arrange
          let sample =
            create_kit_sample_with(name: "shop", kind: Source, lines: [
              "@target(erlang)",
              "pub fn read_clock(zone: String) -> String {",
              "  zone",
              "}",
              "",
              "@target(javascript)",
              "pub fn read_clock(_zone: String) -> String {",
              "  \"now\"",
              "}",
            ])
            |> add_file(path: "gleam.toml", source: "name = \"shop\"\n")

          // Act
          let problems = run_rule(sample, function_doc())

          // Assert
          problems
          |> should
          |> have_problems([
            create_expected_problem(
              at: "pub fn read_clock(zone",
              message: "the public function read_clock has no doc comment: add one that says what it does and what it returns",
            ),
          ])
          |> or_fail_with("Expected one problem for both definitions")
        },
      ),
    ]),
    // The rule Docs.FunctionExample: the doc comment of each public function in `src` has a block of Gleam code.
    group("Docs.FunctionExample", [
      it(
        "says that it cannot place a module beside a pattern that it does not read",
        fn() {
          // Arrange
          let sample =
            create_sample(
              path: "src/shop/cart.gleam",
              source: "pub fn get_one() -> Int {\n  1\n}\n",
            )
            |> add_file(
              path: "gleam.toml",
              source: "name = \"shop\"\ninternal_modules = [\"shop/[ab]*\"]\n",
            )

          // Act
          let problems = run_rule(sample, function_example())

          // Assert
          problems
          |> should
          |> have_problems([
            create_expected_problem(
              at: "internal_modules",
              message: "the rule cannot tell whether shop/cart is hidden, because it does not read the pattern \"shop/[ab]*\" of internal_modules: write each pattern with folder names, * and **, where ** stands for whole folders",
            )
            |> set_path("gleam.toml"),
          ])
          |> or_fail_with("Expected one finding on the pattern")
        },
      ),
      it("follows the internal_modules of gleam.toml", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "src/shop/private/price.gleam",
            source: "/// Gives one.\npub fn get_one() -> Int {\n  1\n}\n",
          )
          |> add_file(
            path: "src/shop/internal/price.gleam",
            source: "/// Gives one.\npub fn get_one() -> Int {\n  1\n}\n",
          )
          |> add_file(
            path: "gleam.toml",
            source: "name = \"shop\"\ninternal_modules = [\"$PACKAGE/private/*\"]\n",
          )

        // Act
        let problems = run_rule(sample, function_example())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn get_one",
            message: "the doc comment of get_one has no Gleam example: add one with its imports",
          )
          |> set_path("src/shop/internal/price.gleam"),
        ])
        |> or_fail_with(
          "Expected only the module that gleam.toml leaves public",
        )
      }),
      it("reports a doc comment with no Gleam block", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "/// Gets one.",
            "pub fn get_one() -> Int {",
            "  1",
            "}",
          ])
          |> add_file(path: "gleam.toml", source: "name = \"shop\"\n")

        // Act
        let problems = run_rule(sample, function_example())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn get_one",
            message: "the doc comment of get_one has no Gleam example: add one with its imports",
          ),
        ])
        |> or_fail_with("Expected the missing example to be reported")
      }),
      it("reports a function with no doc comment", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn get_one() -> Int {",
            "  1",
            "}",
          ])
          |> add_file(path: "gleam.toml", source: "name = \"shop\"\n")

        // Act
        let problems = run_rule(sample, function_example())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn get_one",
            message: "the doc comment of get_one has no Gleam example: add one with its imports",
          ),
        ])
        |> or_fail_with("Expected no comment to mean no example")
      }),
      it("does not count a block of another language", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "/// Gets one.",
            "///",
            "/// ```sh",
            "/// gleam run",
            "/// ```",
            "pub fn get_one() -> Int {",
            "  1",
            "}",
          ])
          |> add_file(path: "gleam.toml", source: "name = \"shop\"\n")

        // Act
        let problems = run_rule(sample, function_example())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn get_one",
            message: "the doc comment of get_one has no Gleam example: add one with its imports",
          ),
        ])
        |> or_fail_with("Expected only a Gleam block to count")
      }),
      it("accepts a doc comment with a Gleam block", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "/// Gets one.",
            "///",
            "/// ```gleam",
            "/// get_one()",
            "/// ```",
            "pub fn get_one() -> Int {",
            "  1",
            "}",
          ])
          |> add_file(path: "gleam.toml", source: "name = \"shop\"\n")

        // Act
        let problems = run_rule(sample, function_example())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected a Gleam block to pass")
      }),
      it("accepts an internal public function with no example", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "/// Empties the cache.",
            "@internal",
            "pub fn reset_cache() -> Nil {",
            "  Nil",
            "}",
          ])
          |> add_file(path: "gleam.toml", source: "name = \"shop\"\n")

        // Act
        let problems = run_rule(sample, function_example())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected an internal function to pass")
      }),
      it(
        "accepts one example for a function with a definition for each target",
        fn() {
          // Arrange
          let sample =
            create_kit_sample_with(name: "shop", kind: Source, lines: [
              "/// The time in the zone.",
              "///",
              "/// ```gleam",
              "/// read_clock(\"UTC\")",
              "/// ```",
              "@target(erlang)",
              "pub fn read_clock(zone: String) -> String {",
              "  zone",
              "}",
              "",
              "@target(javascript)",
              "pub fn read_clock(_zone: String) -> String {",
              "  \"now\"",
              "}",
            ])
            |> add_file(path: "gleam.toml", source: "name = \"shop\"\n")

          // Act
          let problems = run_rule(sample, function_example())

          // Assert
          problems
          |> should
          |> have_problems([])
          |> or_fail_with("Expected one example for both targets to pass")
        },
      ),
    ]),
    // The rule Docs.ModuleDoc: each module in `src` has a `////` comment.
    group("Docs.ModuleDoc", [
      it("reports a module with no module comment", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "/// The total.",
            "pub fn get_total() -> Int {",
            "  0",
            "}",
          ])

        // Act
        let problems = run_rule(sample, module_doc())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "/// The total.",
            message: "this module has no //// comment: add one that says what the module is for",
          ),
        ])
        |> or_fail_with("Expected the module to be reported")
      }),
      it("accepts a module with a module comment", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "//// Sums the prices of a cart.",
            "",
            "pub fn get_total() -> Int {",
            "  0",
            "}",
          ])

        // Act
        let problems = run_rule(sample, module_doc())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected a module comment to pass")
      }),
      it("checks a hidden module too", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(
            name: "shop/internal/codec/price",
            kind: Source,
            lines: ["pub fn get_total() -> Int {", "  0", "}"],
          )

        // Act
        let problems = run_rule(sample, module_doc())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn get_total",
            message: "this module has no //// comment: add one that says what the module is for",
          ),
        ])
        |> or_fail_with("Expected a hidden module to need a module comment")
      }),
      it("accepts a test file", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop_test", kind: Test, lines: [
            "pub fn tests() -> Int {",
            "  0",
            "}",
          ])

        // Act
        let problems = run_rule(sample, module_doc())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected a test file to pass")
      }),
    ]),
    // The rule Docs.TypeDoc: each public type in `src` has a doc comment.
    group("Docs.TypeDoc", [
      it(
        "says that it cannot place a module beside a pattern that it does not read",
        fn() {
          // Arrange
          let sample =
            create_sample(
              path: "src/shop/cart.gleam",
              source: "pub type Cart {\n  Cart\n}\n",
            )
            |> add_file(
              path: "gleam.toml",
              source: "name = \"shop\"\ninternal_modules = [\"shop/[ab]*\"]\n",
            )

          // Act
          let problems = run_rule(sample, type_doc())

          // Assert
          problems
          |> should
          |> have_problems([
            create_expected_problem(
              at: "internal_modules",
              message: "the rule cannot tell whether shop/cart is hidden, because it does not read the pattern \"shop/[ab]*\" of internal_modules: write each pattern with folder names, * and **, where ** stands for whole folders",
            )
            |> set_path("gleam.toml"),
          ])
          |> or_fail_with("Expected one finding on the pattern")
        },
      ),
      it("follows the internal_modules of gleam.toml", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "src/shop/private/price.gleam",
            source: "pub type Cart {\n  Cart\n}\n",
          )
          |> add_file(
            path: "src/shop/internal/price.gleam",
            source: "pub type Cart {\n  Cart\n}\n",
          )
          |> add_file(
            path: "gleam.toml",
            source: "name = \"shop\"\ninternal_modules = [\"$PACKAGE/private/*\"]\n",
          )

        // Act
        let problems = run_rule(sample, type_doc())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub type Cart",
            message: "the public type Cart has no doc comment: add one that says what it holds",
          )
          |> set_path("src/shop/internal/price.gleam"),
        ])
        |> or_fail_with(
          "Expected only the module that gleam.toml leaves public",
        )
      }),
      it("reports a public type with no doc comment", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub type Cart {",
            "  /// A cart.",
            "  Cart(total: Int)",
            "}",
          ])
          |> add_file(path: "gleam.toml", source: "name = \"shop\"\n")

        // Act
        let problems = run_rule(sample, type_doc())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub type Cart",
            message: "the public type Cart has no doc comment: add one that says what it holds",
          ),
        ])
        |> or_fail_with("Expected Cart to be reported")
      }),
      it("reports a public type alias with no doc comment", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub type Total =",
            "  Int",
          ])
          |> add_file(path: "gleam.toml", source: "name = \"shop\"\n")

        // Act
        let problems = run_rule(sample, type_doc())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub type Total",
            message: "the public type Total has no doc comment: add one that says what it holds",
          ),
        ])
        |> or_fail_with("Expected the alias to be reported")
      }),
      it("accepts an opaque type with a doc comment", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "/// A cart.",
            "pub opaque type Cart {",
            "  Cart(total: Int)",
            "}",
          ])
          |> add_file(path: "gleam.toml", source: "name = \"shop\"\n")

        // Act
        let problems = run_rule(sample, type_doc())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected a doc comment to pass")
      }),
      it("accepts a private type", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "type Cart {",
            "  Cart(total: Int)",
            "}",
          ])
          |> add_file(path: "gleam.toml", source: "name = \"shop\"\n")

        // Act
        let problems = run_rule(sample, type_doc())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected a private type to pass")
      }),
      it("accepts an internal public type with no doc comment", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "@internal",
            "pub type Cache {",
            "  Cache(size: Int)",
            "}",
          ])
          |> add_file(path: "gleam.toml", source: "name = \"shop\"\n")

        // Act
        let problems = run_rule(sample, type_doc())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected an internal type to pass")
      }),
    ]),
  ])
}
