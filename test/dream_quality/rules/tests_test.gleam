//// The tests of the module dream_quality/rules/tests: one group for each
//// of its rules.

import dream_quality.{Test}
import dream_quality/rules/tests.{
  no_compared_bool, no_lost_assertion, one_matcher_per_file,
  test_file_for_module,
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
  describe("dream_quality/rules/tests", [
    // The rule Tests.NoComparedBool: no matcher of `Bool` gets a comparison.
    group("Tests.NoComparedBool", [
      it("reports a comparison that goes into be_true", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop_test", kind: Test, lines: [
            "import my_test/matchers.{be_true, should}",
            "",
            "pub fn adds() -> Outcome {",
            "  { 1 + 1 == 2 }",
            "  |> should",
            "  |> be_true",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            no_compared_bool(
              matchers: [
                "my_test/matchers.be_true",
                "my_test/matchers.be_false",
              ],
              steps: ["my_test/matchers.should"],
            ),
          )

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "{ 1 + 1 == 2 }",
            message: "be_true gets a comparison, so a failure shows only True or False: give the values to a matcher that compares them, and that shows both",
          ),
        ])
        |> or_fail_with("Expected the comparison to be reported")
      }),
      it("reports comparisons joined in a block", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop_test", kind: Test, lines: [
            "import my_test/matchers",
            "",
            "pub fn trims() -> Outcome {",
            "  { trim(\" a \") == \"a\" && trim(\"\") == \"\" }",
            "  |> matchers.should",
            "  |> matchers.be_false",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            no_compared_bool(
              matchers: [
                "my_test/matchers.be_true",
                "my_test/matchers.be_false",
              ],
              steps: ["my_test/matchers.should"],
            ),
          )

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "{ trim",
            message: "be_false gets a comparison, so a failure shows only True or False: give the values to a matcher that compares them, and that shows both",
          ),
        ])
        |> or_fail_with("Expected a block of comparisons to be reported")
      }),
      it("accepts a function that gives a Bool", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop_test", kind: Test, lines: [
            "import my_test/matchers.{be_true, should}",
            "",
            "pub fn opens() -> Outcome {",
            "  is_open(shop)",
            "  |> should",
            "  |> be_true",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            no_compared_bool(
              matchers: [
                "my_test/matchers.be_true",
                "my_test/matchers.be_false",
              ],
              steps: ["my_test/matchers.should"],
            ),
          )

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected a Bool from a function to pass")
      }),
      it("accepts a comparison that a step that is not listed changes", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop_test", kind: Test, lines: [
            "import my_test/matchers.{be_true, should}",
            "",
            "pub fn opens() -> Outcome {",
            "  { 1 == 2 }",
            "  |> bool.negate",
            "  |> should",
            "  |> be_true",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            no_compared_bool(
              matchers: [
                "my_test/matchers.be_true",
                "my_test/matchers.be_false",
              ],
              steps: ["my_test/matchers.should"],
            ),
          )

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the rule to follow only the listed steps")
      }),
      it("accepts a comparison that goes into be_equal", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop_test", kind: Test, lines: [
            "import my_test/matchers.{be_equal, should}",
            "",
            "pub fn adds() -> Outcome {",
            "  { 1 + 1 == 2 }",
            "  |> should",
            "  |> be_equal(True)",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            no_compared_bool(
              matchers: [
                "my_test/matchers.be_true",
                "my_test/matchers.be_false",
              ],
              steps: ["my_test/matchers.should"],
            ),
          )

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected only the listed matchers to count")
      }),
      it(
        "accepts a comparison through a step that is imported and not listed",
        fn() {
          // Arrange
          let sample =
            create_kit_sample_with(name: "shop_test", kind: Test, lines: [
              "import gleam/bool",
              "import my_test/matchers.{be_true, should}",
              "",
              "pub fn opens() -> Outcome {",
              "  { 1 == 2 }",
              "  |> bool.negate",
              "  |> should",
              "  |> be_true",
              "}",
            ])

          // Act
          let problems =
            run_rule(
              sample,
              no_compared_bool(
                matchers: [
                  "my_test/matchers.be_true",
                  "my_test/matchers.be_false",
                ],
                steps: ["my_test/matchers.should"],
              ),
            )

          // Assert
          problems
          |> should
          |> have_problems([])
          |> or_fail_with("Expected a step that is not listed to stop the rule")
        },
      ),
    ]),
    // The rule Tests.NoLostAssertion: no test throws the result of an assertion away.
    group("Tests.NoLostAssertion", [
      it("reports an assertion that a line follows", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop_test", kind: Test, lines: [
            "import my_test/matchers.{be_equal, or_fail_with, should}",
            "",
            "pub fn adds() -> Result(Nil, String) {",
            "  1 |> should |> be_equal(1) |> or_fail_with(\"one\")",
            "  2 |> should |> be_equal(2) |> or_fail_with(\"two\")",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            no_lost_assertion(assertions: ["my_test/matchers.or_fail_with"]),
          )

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "1 |> should",
            message: "the result of this assertion is thrown away, so it can never fail the test: make it the last line of the test, and move the other check into a test of its own",
          ),
        ])
        |> or_fail_with("Expected the first assertion to be reported")
      }),
      it("reports an assertion that let _ takes", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop_test", kind: Test, lines: [
            "import my_test/matchers.{be_equal, or_fail_with, should}",
            "",
            "pub fn adds() -> Nil {",
            "  let _ = 1 |> should |> be_equal(1) |> or_fail_with(\"one\")",
            "  Nil",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            no_lost_assertion(assertions: ["my_test/matchers.or_fail_with"]),
          )

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "1 |> should",
            message: "the result of this assertion is thrown away, so it can never fail the test: make it the last line of the test, and move the other check into a test of its own",
          ),
        ])
        |> or_fail_with("Expected let _ to lose the assertion")
      }),
      it("reports an assertion through the name of the module", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop_test", kind: Test, lines: [
            "import my_test/matchers",
            "",
            "pub fn adds() -> Result(Nil, String) {",
            "  matchers.or_fail_with(1, \"one\")",
            "  matchers.or_fail_with(2, \"two\")",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            no_lost_assertion(assertions: ["my_test/matchers.or_fail_with"]),
          )

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "matchers.or_fail_with(1",
            message: "the result of this assertion is thrown away, so it can never fail the test: make it the last line of the test, and move the other check into a test of its own",
          ),
        ])
        |> or_fail_with("Expected a qualified call to be reported")
      }),
      it("accepts one assertion as the last line", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop_test", kind: Test, lines: [
            "import my_test/matchers.{be_equal, or_fail_with, should}",
            "",
            "pub fn adds() -> Result(Nil, String) {",
            "  let total = 1 + 1",
            "  total |> should |> be_equal(2) |> or_fail_with(\"two\")",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            no_lost_assertion(assertions: ["my_test/matchers.or_fail_with"]),
          )

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the last assertion to pass")
      }),
      it("accepts an assertion that a let keeps", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop_test", kind: Test, lines: [
            "import my_test/matchers.{be_equal, or_fail_with, should}",
            "",
            "pub fn adds() -> Result(Nil, String) {",
            "  let first = 1 |> should |> be_equal(1) |> or_fail_with(\"one\")",
            "  first",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            no_lost_assertion(assertions: ["my_test/matchers.or_fail_with"]),
          )

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected a kept result to pass")
      }),
      it("accepts a sample test inside a list of tests", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop_test", kind: Test, lines: [
            "import my_test/matchers.{or_fail_with}",
            "",
            "pub fn samples() -> List(fn() -> Result(Nil, String)) {",
            "  [fn() { or_fail_with(1, \"one\") }, fn() { or_fail_with(2, \"two\") }]",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            no_lost_assertion(assertions: ["my_test/matchers.or_fail_with"]),
          )

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with(
          "Expected an assertion that each function returns to pass",
        )
      }),
      it("reports a lost assertion in a block", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop_test", kind: Test, lines: [
            "import my_test/matchers.{or_fail_with}",
            "",
            "pub fn adds() -> Result(Nil, String) {",
            "  {",
            "    or_fail_with(1, \"one\")",
            "    or_fail_with(2, \"two\")",
            "  }",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            no_lost_assertion(assertions: ["my_test/matchers.or_fail_with"]),
          )

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "or_fail_with(1",
            message: "the result of this assertion is thrown away, so it can never fail the test: make it the last line of the test, and move the other check into a test of its own",
          ),
        ])
        |> or_fail_with("Expected an assertion in a block to be reported")
      }),
      it("reports a pipe into a capture and into a name", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop_test", kind: Test, lines: [
            "import my_test/matchers.{or_fail_with}",
            "",
            "pub fn adds() -> Result(Nil, String) {",
            "  1 |> or_fail_with(_, \"one\")",
            "  2 |> or_fail_with",
            "  3 |> or_fail_with(\"three\")",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            no_lost_assertion(assertions: ["my_test/matchers.or_fail_with"]),
          )

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "1 |> or_fail_with",
            message: "the result of this assertion is thrown away, so it can never fail the test: make it the last line of the test, and move the other check into a test of its own",
          ),
          create_expected_problem(
            at: "2 |> or_fail_with",
            message: "the result of this assertion is thrown away, so it can never fail the test: make it the last line of the test, and move the other check into a test of its own",
          ),
        ])
        |> or_fail_with("Expected both pipes to be reported")
      }),
      it("accepts a lost call that is no assertion", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop_test", kind: Test, lines: [
            "import gleam/io",
            "",
            "pub fn adds() -> Int {",
            "  io.println(\"start\")",
            "  1 + 1",
            "  2",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            no_lost_assertion(assertions: ["my_test/matchers.or_fail_with"]),
          )

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected only a listed function to count")
      }),
    ]),
    // The rule Tests.OneMatcherPerFile: a file has one matcher.
    group("Tests.OneMatcherPerFile", [
      it("reports a second matcher in a file", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "matchers/first", kind: Test, lines: [
            "import my_test/types.{type MatchResult}",
            "",
            "pub fn extract_first(result: MatchResult(List(a))) -> MatchResult(a) {",
            "  todo",
            "}",
            "",
            "pub fn extract_last(result: MatchResult(List(a))) -> MatchResult(a) {",
            "  todo",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            one_matcher_per_file(type_name: "my_test/types.MatchResult"),
          )

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn extract_last",
            message: "this file has the matcher extract_first at line 3 already: move extract_last into a file of its own",
          ),
        ])
        |> or_fail_with("Expected the second matcher to be reported")
      }),
      it("finds the type through the name of its module", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "matchers/first", kind: Test, lines: [
            "import my_test/types",
            "",
            "pub fn extract_first(result: types.MatchResult(List(a))) -> types.MatchResult(a) {",
            "  todo",
            "}",
            "",
            "pub fn extract_last(result: types.MatchResult(List(a))) -> types.MatchResult(a) {",
            "  todo",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            one_matcher_per_file(type_name: "my_test/types.MatchResult"),
          )

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn extract_last",
            message: "this file has the matcher extract_first at line 3 already: move extract_last into a file of its own",
          ),
        ])
        |> or_fail_with("Expected a qualified type to count")
      }),
      it("accepts a matcher and another public function", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "matchers/first", kind: Test, lines: [
            "import my_test/types.{type MatchResult}",
            "",
            "pub fn extract_first(result: MatchResult(List(a))) -> MatchResult(a) {",
            "  todo",
            "}",
            "",
            "pub fn describe_first(items: List(a)) -> String {",
            "  todo",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            one_matcher_per_file(type_name: "my_test/types.MatchResult"),
          )

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected a function that is no matcher to pass")
      }),
      it("accepts a type of the same name from another module", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "matchers/first", kind: Test, lines: [
            "import other/types.{type MatchResult}",
            "",
            "pub fn extract_first(result: MatchResult(List(a))) -> MatchResult(a) {",
            "  todo",
            "}",
            "",
            "pub fn extract_last(result: MatchResult(List(a))) -> MatchResult(a) {",
            "  todo",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            one_matcher_per_file(type_name: "my_test/types.MatchResult"),
          )

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the module of the type to count")
      }),
      it("accepts a private second function", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "matchers/first", kind: Test, lines: [
            "import my_test/types.{type MatchResult}",
            "",
            "pub fn extract_first(result: MatchResult(List(a))) -> MatchResult(a) {",
            "  todo",
            "}",
            "",
            "fn fail(result: MatchResult(List(a))) -> MatchResult(a) {",
            "  todo",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            one_matcher_per_file(type_name: "my_test/types.MatchResult"),
          )

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected a private function to pass")
      }),
      it("finds the type through an alias of its module", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "matchers/first", kind: Test, lines: [
            "import my_test/types as kinds",
            "import other/types",
            "",
            "pub fn extract_first(result: kinds.MatchResult(List(a))) -> kinds.MatchResult(a) {",
            "  todo",
            "}",
            "",
            "pub fn extract_last(size, result: kinds.MatchResult(List(a))) -> kinds.MatchResult(a) {",
            "  todo",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            one_matcher_per_file(type_name: "my_test/types.MatchResult"),
          )

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn extract_last",
            message: "this file has the matcher extract_first at line 4 already: move extract_last into a file of its own",
          ),
        ])
        |> or_fail_with(
          "Expected the alias to give the module, and a parameter with no type to pass",
        )
      }),
    ]),
    // The rule Tests.TestFileForModule: each public module with a public function has a test file.
    group("Tests.TestFileForModule", [
      it("accepts a Gleam file in no src folder, which is no module", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "examples/snippets/compile_errors/old_api.gleam",
            source: "pub fn get_total() -> Int {\n  0\n}\n",
          )
          |> add_file(
            path: "scripts/release.gleam",
            source: "pub fn main() -> Int {\n  0\n}\n",
          )
          |> add_file(
            path: "build.gleam",
            source: "pub fn main() -> Int {\n  0\n}\n",
          )
          |> add_file(
            path: "tools/test/fake.gleam",
            source: "pub fn main() -> Int {\n  0\n}\n",
          )
          |> add_file(
            path: "tools/dev/fake.gleam",
            source: "pub fn main() -> Int {\n  0\n}\n",
          )

        // Act
        let problems = run_rule(sample, test_file_for_module())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected no module outside src to need a test file")
      }),
      it(
        "reports a module in the src folder of a package inside the package",
        fn() {
          // Arrange
          let sample =
            create_sample(
              path: "examples/shop/src/shop/cart.gleam",
              source: "pub fn get_total() -> Int {\n  0\n}\n",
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
            |> set_path("examples/shop/src/shop/cart.gleam"),
          ])
          |> or_fail_with(
            "Expected the module of the inner package to be reported",
          )
        },
      ),
      it("accepts a file named src in a folder of test", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "test/src/helpers.gleam",
            source: "pub fn get_total() -> Int {\n  0\n}\n",
          )

        // Act
        let problems = run_rule(sample, test_file_for_module())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected a module of test to need no test file")
      }),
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
        |> or_fail_with(
          "Expected a module with only internal functions to pass",
        )
      }),
    ]),
  ])
}
