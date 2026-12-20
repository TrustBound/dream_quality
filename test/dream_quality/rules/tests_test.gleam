//// The tests of the module dream_quality/rules/tests: one group for each
//// of its rules.

import dream_quality.{Test}
import dream_quality/rules/tests.{
  arrange_act_assert, get_joined_sections, get_optional_sections,
  no_compared_bool, no_lost_assertion, one_matcher_per_file, set_joined_sections,
  set_optional_sections, test_file_for_module,
}
import dream_quality/sample.{
  add_file, create_expected_problem, create_sample, run_rule, set_path,
}
import dream_test/matchers.{be_equal, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, group, it}
import fixtures/snapshots.{create_kit_sample_with}
import matchers/have_problems.{have_problems}
import snippets/doc/rules/joined_sections.{create_joined_rule, get_joined}
import snippets/doc/rules/optional_sections.{create_optional_rule, get_optional}

pub fn tests() -> TestSuite {
  describe("dream_quality/rules/tests", [
    // The rule Tests.ArrangeActAssert: each test has a line for each of its sections.
    group("Tests.ArrangeActAssert", [
      it("accepts a test with its three lines in order", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "cart_test", kind: Test, lines: [
            "import my_test/unit.{it}",
            "",
            "pub fn adds() {",
            "  it(\"adds\", fn() {",
            "    // Arrange",
            "    let cart = [1, 2]",
            "",
            "    // Act",
            "    let total = sum(cart)",
            "",
            "    // Assert",
            "    total",
            "    |> should",
            "    |> be_equal(3)",
            "    |> or_fail_with(\"Expected 3\")",
            "  })",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            arrange_act_assert(functions: ["my_test/unit.it"], sections: [
              "Arrange",
              "Act",
              "Assert",
            ])
              |> set_optional_sections(["Arrange"]),
          )

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the three lines to pass")
      }),
      it("accepts a test with nothing to arrange", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "cart_test", kind: Test, lines: [
            "import my_test/unit.{it}",
            "",
            "pub fn adds() {",
            "  it(\"adds\", fn() {",
            "    // Act",
            "    let total = sum([1, 2])",
            "",
            "    // Assert",
            "    total",
            "    |> should",
            "    |> be_equal(3)",
            "    |> or_fail_with(\"Expected 3\")",
            "  })",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            arrange_act_assert(functions: ["my_test/unit.it"], sections: [
              "Arrange",
              "Act",
              "Assert",
            ])
              |> set_optional_sections(["Arrange"]),
          )

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected a test without Arrange to pass")
      }),
      it("accepts text after the word", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "cart_test", kind: Test, lines: [
            "import my_test/unit.{it}",
            "",
            "pub fn adds() {",
            "  it(\"adds\", fn() {",
            "    // Arrange: a cart of two",
            "    let cart = [1, 2]",
            "",
            "    // Act the sum",
            "    let total = sum(cart)",
            "",
            "    // Assert",
            "    total",
            "    |> should",
            "    |> be_equal(3)",
            "    |> or_fail_with(\"Expected 3\")",
            "  })",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            arrange_act_assert(functions: ["my_test/unit.it"], sections: [
              "Arrange",
              "Act",
              "Assert",
            ])
              |> set_optional_sections(["Arrange"]),
          )

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected text after the word to count")
      }),
      it("accepts the words of a team", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "cart_test", kind: Test, lines: [
            "import my_test/unit.{it}",
            "",
            "pub fn adds() {",
            "  it(\"adds\", fn() {",
            "    // Given",
            "    let cart = [1, 2]",
            "",
            "    // When",
            "    let total = sum(cart)",
            "",
            "    // Then",
            "    total",
            "    |> should",
            "    |> be_equal(3)",
            "    |> or_fail_with(\"Expected 3\")",
            "  })",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            arrange_act_assert(functions: ["my_test/unit.it"], sections: [
              "Given",
              "When",
              "Then",
            ]),
          )

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the team's words to count")
      }),
      it("accepts a use before the lines", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "cart_test", kind: Test, lines: [
            "import my_test/unit.{it}",
            "",
            "pub fn adds() {",
            "  it(\"adds\", fn() {",
            "    use cart <- with_cart()",
            "",
            "    // Act",
            "    let total = sum(cart)",
            "",
            "    // Assert",
            "    total",
            "    |> should",
            "    |> be_equal(3)",
            "    |> or_fail_with(\"Expected 3\")",
            "  })",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            arrange_act_assert(functions: ["my_test/unit.it"], sections: [
              "Arrange",
              "Act",
              "Assert",
            ])
              |> set_optional_sections(["Arrange"]),
          )

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected a use line to keep the lines in the body")
      }),
      it("reports a test with no line Act", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "cart_test", kind: Test, lines: [
            "import my_test/unit.{it}",
            "",
            "pub fn adds() {",
            "  it(\"adds\", fn() {",
            "    // Arrange",
            "    let cart = [1, 2]",
            "    let total = sum(cart)",
            "",
            "    // Assert",
            "    total",
            "    |> should",
            "    |> be_equal(3)",
            "    |> or_fail_with(\"Expected 3\")",
            "  })",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            arrange_act_assert(functions: ["my_test/unit.it"], sections: [
              "Arrange",
              "Act",
              "Assert",
            ])
              |> set_optional_sections(["Arrange"]),
          )

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "fn() {",
            message: "this test has no line `// Act`: put `// Arrange` (when the test has it), `// Act` and `// Assert` each on a line of its own between the statements of the test, in that order",
          ),
        ])
        |> or_fail_with("Expected the missing Act to be reported")
      }),
      it("reports a test that acts and asserts in one pipe", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "cart_test", kind: Test, lines: [
            "import my_test/unit.{it}",
            "",
            "pub fn adds() {",
            "  it(\"adds\", fn() {",
            "    sum([1, 2])",
            "    |> should",
            "    |> be_equal(3)",
            "    |> or_fail_with(\"Expected 3\")",
            "  })",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            arrange_act_assert(functions: ["my_test/unit.it"], sections: [
              "Arrange",
              "Act",
              "Assert",
            ])
              |> set_optional_sections(["Arrange"]),
          )

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "fn() {",
            message: "this test has no lines `// Act` and `// Assert`: put `// Arrange` (when the test has it), `// Act` and `// Assert` each on a line of its own between the statements of the test, in that order; the test has fewer statements than lines, so give the result of the call a name with `let`, then assert on that name",
          ),
        ])
        |> or_fail_with("Expected one pipe to be reported")
      }),
      it("reports a line with no statement under it", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "cart_test", kind: Test, lines: [
            "import my_test/unit.{it}",
            "",
            "pub fn adds() {",
            "  it(\"adds\", fn() {",
            "    // Act",
            "    // Assert",
            "    sum([1, 2])",
            "    |> should",
            "    |> be_equal(3)",
            "    |> or_fail_with(\"Expected 3\")",
            "  })",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            arrange_act_assert(functions: ["my_test/unit.it"], sections: [
              "Arrange",
              "Act",
              "Assert",
            ])
              |> set_optional_sections(["Arrange"]),
          )

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "fn() {",
            message: "the line `// Act` has no statement under it: give each line a statement of its own; when the call and the assertion are one pipe, give the result of the call a name with `let`, then assert on that name",
          ),
        ])
        |> or_fail_with("Expected the empty Act to be reported")
      }),
      it("reports a last line with no statement under it", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "cart_test", kind: Test, lines: [
            "import my_test/unit.{it}",
            "",
            "pub fn adds() {",
            "  it(\"adds\", fn() {",
            "    // Act",
            "    let total = sum([1, 2])",
            "    total |> should |> be_equal(3) |> or_fail_with(\"Expected 3\")",
            "",
            "    // Assert",
            "  })",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            arrange_act_assert(functions: ["my_test/unit.it"], sections: [
              "Arrange",
              "Act",
              "Assert",
            ])
              |> set_optional_sections(["Arrange"]),
          )

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "fn() {",
            message: "the line `// Assert` has no statement under it: give each line a statement of its own; when the call and the assertion are one pipe, give the result of the call a name with `let`, then assert on that name",
          ),
        ])
        |> or_fail_with("Expected the empty Assert at the end to be reported")
      }),
      it("reports a line two times", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "cart_test", kind: Test, lines: [
            "import my_test/unit.{it}",
            "",
            "pub fn adds() {",
            "  it(\"adds\", fn() {",
            "    // Act",
            "    let cart = [1, 2]",
            "",
            "    // Act",
            "    let total = sum(cart)",
            "",
            "    // Assert",
            "    total",
            "    |> should",
            "    |> be_equal(3)",
            "    |> or_fail_with(\"Expected 3\")",
            "  })",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            arrange_act_assert(functions: ["my_test/unit.it"], sections: [
              "Arrange",
              "Act",
              "Assert",
            ])
              |> set_optional_sections(["Arrange"]),
          )

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "fn() {",
            message: "this test has the line `// Act` 2 times: keep one",
          ),
        ])
        |> or_fail_with("Expected the second Act to be reported")
      }),
      it("reports Assert before Act", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "cart_test", kind: Test, lines: [
            "import my_test/unit.{it}",
            "",
            "pub fn adds() {",
            "  it(\"adds\", fn() {",
            "    // Assert",
            "    let total = sum([1, 2])",
            "",
            "    // Act",
            "    total",
            "    |> should",
            "    |> be_equal(3)",
            "    |> or_fail_with(\"Expected 3\")",
            "  })",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            arrange_act_assert(functions: ["my_test/unit.it"], sections: [
              "Arrange",
              "Act",
              "Assert",
            ])
              |> set_optional_sections(["Arrange"]),
          )

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "fn() {",
            message: "the line `// Act` comes after the line `// Assert`: put the lines in the order `// Arrange`, `// Act`, `// Assert`",
          ),
        ])
        |> or_fail_with("Expected the order to be reported")
      }),
      it("reports an Arrange after Act", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "cart_test", kind: Test, lines: [
            "import my_test/unit.{it}",
            "",
            "pub fn adds() {",
            "  it(\"adds\", fn() {",
            "    // Act",
            "    let total = sum([1, 2])",
            "",
            "    // Arrange",
            "    let expected = 3",
            "",
            "    // Assert",
            "    total",
            "    |> should",
            "    |> be_equal(3)",
            "    |> or_fail_with(\"Expected 3\")",
            "  })",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            arrange_act_assert(functions: ["my_test/unit.it"], sections: [
              "Arrange",
              "Act",
              "Assert",
            ])
              |> set_optional_sections(["Arrange"]),
          )

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "fn() {",
            message: "the line `// Arrange` comes after the line `// Act`: put the lines in the order `// Arrange`, `// Act`, `// Assert`",
          ),
        ])
        |> or_fail_with(
          "Expected the optional Arrange out of place to be reported",
        )
      }),
      it("does not count a word in other case", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "cart_test", kind: Test, lines: [
            "import my_test/unit.{it}",
            "",
            "pub fn adds() {",
            "  it(\"adds\", fn() {",
            "    // act",
            "    let total = sum([1, 2])",
            "",
            "    // Assert",
            "    total",
            "    |> should",
            "    |> be_equal(3)",
            "    |> or_fail_with(\"Expected 3\")",
            "  })",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            arrange_act_assert(functions: ["my_test/unit.it"], sections: [
              "Arrange",
              "Act",
              "Assert",
            ])
              |> set_optional_sections(["Arrange"]),
          )

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "fn() {",
            message: "this test has no line `// Act`: put `// Arrange` (when the test has it), `// Act` and `// Assert` each on a line of its own between the statements of the test, in that order",
          ),
        ])
        |> or_fail_with("Expected the word in lower case not to count")
      }),
      it("does not count a word that a comma follows", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "cart_test", kind: Test, lines: [
            "import my_test/unit.{it}",
            "",
            "pub fn adds() {",
            "  it(\"adds\", fn() {",
            "    // Arrange, Act",
            "    let total = sum([1, 2])",
            "",
            "    // Assert",
            "    total",
            "    |> should",
            "    |> be_equal(3)",
            "    |> or_fail_with(\"Expected 3\")",
            "  })",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            arrange_act_assert(functions: ["my_test/unit.it"], sections: [
              "Arrange",
              "Act",
              "Assert",
            ])
              |> set_optional_sections(["Arrange"]),
          )

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "fn() {",
            message: "this test has no line `// Act`: put `// Arrange` (when the test has it), `// Act` and `// Assert` each on a line of its own between the statements of the test, in that order",
          ),
        ])
        |> or_fail_with("Expected the line Arrange, Act not to count")
      }),
      it("does not count a line of three slashes", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "cart_test", kind: Test, lines: [
            "import my_test/unit.{it}",
            "",
            "pub fn adds() {",
            "  it(\"adds\", fn() {",
            "    /// Act",
            "    let total = sum([1, 2])",
            "",
            "    // Assert",
            "    total",
            "    |> should",
            "    |> be_equal(3)",
            "    |> or_fail_with(\"Expected 3\")",
            "  })",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            arrange_act_assert(functions: ["my_test/unit.it"], sections: [
              "Arrange", "Act", "Assert",
            ])
              |> set_optional_sections(["Arrange"]),
          )

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "fn() {",
            message: "this test has no line `// Act`: put `// Arrange` (when the test has it), `// Act` and `// Assert` each on a line of its own between the statements of the test, in that order",
          ),
        ])
        |> or_fail_with("Expected the line of three slashes not to count")
      }),
      it("does not count a line inside a block", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "cart_test", kind: Test, lines: [
            "import my_test/unit.{it}",
            "",
            "pub fn adds() {",
            "  it(\"adds\", fn() {",
            "    let total = {",
            "      // Act",
            "      sum([1, 2])",
            "    }",
            "",
            "    // Assert",
            "    total",
            "    |> should",
            "    |> be_equal(3)",
            "    |> or_fail_with(\"Expected 3\")",
            "  })",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            arrange_act_assert(functions: ["my_test/unit.it"], sections: [
              "Arrange",
              "Act",
              "Assert",
            ])
              |> set_optional_sections(["Arrange"]),
          )

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "fn() {",
            message: "this test has no line `// Act`: put `// Arrange` (when the test has it), `// Act` and `// Assert` each on a line of its own between the statements of the test, in that order",
          ),
        ])
        |> or_fail_with("Expected the line in the block not to count")
      }),
      it("does not count a line inside a pipe", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "cart_test", kind: Test, lines: [
            "import my_test/unit.{it}",
            "",
            "pub fn adds() {",
            "  it(\"adds\", fn() {",
            "    // Act",
            "    let total = sum([1, 2])",
            "",
            "    total",
            "    |> should",
            "    // Assert",
            "    |> be_equal(3)",
            "    |> or_fail_with(\"Expected 3\")",
            "  })",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            arrange_act_assert(functions: ["my_test/unit.it"], sections: [
              "Arrange",
              "Act",
              "Assert",
            ])
              |> set_optional_sections(["Arrange"]),
          )

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "fn() {",
            message: "this test has no line `// Assert`: put `// Arrange` (when the test has it), `// Act` and `// Assert` each on a line of its own between the statements of the test, in that order",
          ),
        ])
        |> or_fail_with("Expected the line in the pipe not to count")
      }),
      it("does not count a line inside a text", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "cart_test", kind: Test, lines: [
            "import my_test/unit.{it}",
            "",
            "pub fn adds() {",
            "  it(\"adds\", fn() {",
            "    let text = \"",
            "    // Act",
            "    \"",
            "    let total = sum([1, 2])",
            "",
            "    // Assert",
            "    total",
            "    |> should",
            "    |> be_equal(3)",
            "    |> or_fail_with(\"Expected 3\")",
            "  })",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            arrange_act_assert(functions: ["my_test/unit.it"], sections: [
              "Arrange",
              "Act",
              "Assert",
            ])
              |> set_optional_sections(["Arrange"]),
          )

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "fn() {",
            message: "this test has no line `// Act`: put `// Arrange` (when the test has it), `// Act` and `// Assert` each on a line of its own between the statements of the test, in that order",
          ),
        ])
        |> or_fail_with("Expected the line in the text not to count")
      }),
      it("reports a body that is one call", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "cart_test", kind: Test, lines: [
            "import my_test/unit.{it}",
            "",
            "pub fn adds() {",
            "  it(\"adds\", fn() {",
            "    check_cart()",
            "  })",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            arrange_act_assert(functions: ["my_test/unit.it"], sections: [
              "Arrange",
              "Act",
              "Assert",
            ])
              |> set_optional_sections(["Arrange"]),
          )

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "fn() {",
            message: "this test has no lines `// Act` and `// Assert`: put `// Arrange` (when the test has it), `// Act` and `// Assert` each on a line of its own between the statements of the test, in that order; the test has fewer statements than lines, so give the result of the call a name with `let`, then assert on that name",
          ),
        ])
        |> or_fail_with("Expected the body with no lines to be reported")
      }),
      it("finds a test through the name of its module", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "cart_test", kind: Test, lines: [
            "import my_test/unit as spec",
            "",
            "pub fn adds() {",
            "  spec.it(\"adds\", fn() {",
            "    let total = sum([1, 2])",
            "    total",
            "    |> should",
            "    |> be_equal(3)",
            "    |> or_fail_with(\"Expected 3\")",
            "  })",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            arrange_act_assert(functions: ["my_test/unit.it"], sections: [
              "Arrange",
              "Act",
              "Assert",
            ])
              |> set_optional_sections(["Arrange"]),
          )

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "fn() {",
            message: "this test has no lines `// Act` and `// Assert`: put `// Arrange` (when the test has it), `// Act` and `// Assert` each on a line of its own between the statements of the test, in that order",
          ),
        ])
        |> or_fail_with("Expected the test through the alias to be read")
      }),
      it("finds a test through a renamed import", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "cart_test", kind: Test, lines: [
            "import my_test/unit.{it as check}",
            "",
            "pub fn adds() {",
            "  check(\"adds\", fn() {",
            "    let total = sum([1, 2])",
            "    total",
            "    |> should",
            "    |> be_equal(3)",
            "    |> or_fail_with(\"Expected 3\")",
            "  })",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            arrange_act_assert(functions: ["my_test/unit.it"], sections: [
              "Arrange",
              "Act",
              "Assert",
            ])
              |> set_optional_sections(["Arrange"]),
          )

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "fn() {",
            message: "this test has no lines `// Act` and `// Assert`: put `// Arrange` (when the test has it), `// Act` and `// Assert` each on a line of its own between the statements of the test, in that order",
          ),
        ])
        |> or_fail_with("Expected the renamed test function to be read")
      }),
      it("reads the argument run by its label", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "cart_test", kind: Test, lines: [
            "import my_test/unit.{it}",
            "",
            "pub fn adds() {",
            "  it(run: fn() {",
            "    let total = sum([1, 2])",
            "    total",
            "    |> should",
            "    |> be_equal(3)",
            "    |> or_fail_with(\"Expected 3\")",
            "  }, name: \"adds\")",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            arrange_act_assert(functions: ["my_test/unit.it"], sections: [
              "Arrange",
              "Act",
              "Assert",
            ])
              |> set_optional_sections(["Arrange"]),
          )

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "fn() {",
            message: "this test has no lines `// Act` and `// Assert`: put `// Arrange` (when the test has it), `// Act` and `// Assert` each on a line of its own between the statements of the test, in that order",
          ),
        ])
        |> or_fail_with("Expected the labelled run to be read")
      }),
      it("skips a function that is not on the list", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "cart_test", kind: Test, lines: [
            "import other/unit.{it}",
            "",
            "pub fn adds() {",
            "  it(\"adds\", fn() {",
            "    let total = sum([1, 2])",
            "    total",
            "    |> should",
            "    |> be_equal(3)",
            "    |> or_fail_with(\"Expected 3\")",
            "  })",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            arrange_act_assert(functions: ["my_test/unit.it"], sections: [
              "Arrange",
              "Act",
              "Assert",
            ])
              |> set_optional_sections(["Arrange"]),
          )

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected a function off the list to be skipped")
      }),
      it("checks a function of the same module", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "cart_test", kind: Test, lines: [
            "import my_test/unit.{it}",
            "",
            "pub fn adds() {",
            "  it(\"adds\", adds_one)",
            "}",
            "",
            "fn adds_one() {",
            "  sum([1, 2])",
            "  |> should",
            "  |> be_equal(3)",
            "  |> or_fail_with(\"Expected 3\")",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            arrange_act_assert(functions: ["my_test/unit.it"], sections: [
              "Arrange",
              "Act",
              "Assert",
            ])
              |> set_optional_sections(["Arrange"]),
          )

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "adds_one)",
            message: "this test has no lines `// Act` and `// Assert`: put `// Arrange` (when the test has it), `// Act` and `// Assert` each on a line of its own between the statements of the test, in that order; the test has fewer statements than lines, so give the result of the call a name with `let`, then assert on that name",
          ),
        ])
        |> or_fail_with("Expected the named body to be read")
      }),
      it("skips a function of another module", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "cart_test", kind: Test, lines: [
            "import my_test/unit.{it}",
            "",
            "import cart_cases",
            "",
            "pub fn adds() {",
            "  it(\"adds\", cart_cases.adds_one)",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            arrange_act_assert(functions: ["my_test/unit.it"], sections: [
              "Arrange",
              "Act",
              "Assert",
            ])
              |> set_optional_sections(["Arrange"]),
          )

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected a body in another module to be skipped")
      }),
      it("accepts a joined line when the team allows it", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "cart_test", kind: Test, lines: [
            "import my_test/unit.{it}",
            "",
            "pub fn adds() {",
            "  it(\"adds\", fn() {",
            "    // Arrange",
            "    let cart = [1, 2]",
            "",
            "    // Act and Assert",
            "    sum(cart)",
            "    |> should",
            "    |> be_equal(3)",
            "    |> or_fail_with(\"Expected 3\")",
            "  })",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            arrange_act_assert(functions: ["my_test/unit.it"], sections: [
              "Arrange",
              "Act",
              "Assert",
            ])
              |> set_optional_sections(["Arrange"])
              |> set_joined_sections(["Act", "Assert"]),
          )

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the joined line to pass")
      }),
      it("accepts a joined line of three words", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "cart_test", kind: Test, lines: [
            "import my_test/unit.{it}",
            "",
            "pub fn adds() {",
            "  it(\"adds\", fn() {",
            "    // Arrange, Act and Assert",
            "    sum([1, 2])",
            "    |> should",
            "    |> be_equal(3)",
            "    |> or_fail_with(\"Expected 3\")",
            "  })",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            arrange_act_assert(functions: ["my_test/unit.it"], sections: [
              "Arrange",
              "Act",
              "Assert",
            ])
              |> set_optional_sections(["Arrange"])
              |> set_joined_sections(["Arrange", "Act", "Assert"]),
          )

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the joined line of three words to pass")
      }),
      it("reports a joined line two times", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "cart_test", kind: Test, lines: [
            "import my_test/unit.{it}",
            "",
            "pub fn adds() {",
            "  it(\"adds\", fn() {",
            "    // Act and Assert",
            "    let total = sum([1, 2])",
            "",
            "    // Act and Assert",
            "    total",
            "    |> should",
            "    |> be_equal(3)",
            "    |> or_fail_with(\"Expected 3\")",
            "  })",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            arrange_act_assert(functions: ["my_test/unit.it"], sections: [
              "Arrange",
              "Act",
              "Assert",
            ])
              |> set_optional_sections(["Arrange"])
              |> set_joined_sections(["Act", "Assert"]),
          )

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "fn() {",
            message: "this test has the line `// Act and Assert` 2 times: keep one",
          ),
        ])
        |> or_fail_with("Expected the second joined line to be reported")
      }),
      it("reports a joined line next to a line of its word", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "cart_test", kind: Test, lines: [
            "import my_test/unit.{it}",
            "",
            "pub fn adds() {",
            "  it(\"adds\", fn() {",
            "    // Act and Assert",
            "    let total = sum([1, 2])",
            "",
            "    // Act",
            "    total",
            "    |> should",
            "    |> be_equal(3)",
            "    |> or_fail_with(\"Expected 3\")",
            "  })",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            arrange_act_assert(functions: ["my_test/unit.it"], sections: [
              "Arrange",
              "Act",
              "Assert",
            ])
              |> set_optional_sections(["Arrange"])
              |> set_joined_sections(["Act", "Assert"]),
          )

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "fn() {",
            message: "this test has the lines `// Act and Assert` and `// Act`, which name one section two times: keep one of them",
          ),
        ])
        |> or_fail_with(
          "Expected the joined line and Act together to be reported",
        )
      }),
      it("reports a joined line before Arrange", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "cart_test", kind: Test, lines: [
            "import my_test/unit.{it}",
            "",
            "pub fn adds() {",
            "  it(\"adds\", fn() {",
            "    // Act and Assert",
            "    let total = sum([1, 2])",
            "",
            "    // Arrange",
            "    total",
            "    |> should",
            "    |> be_equal(3)",
            "    |> or_fail_with(\"Expected 3\")",
            "  })",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            arrange_act_assert(functions: ["my_test/unit.it"], sections: [
              "Arrange",
              "Act",
              "Assert",
            ])
              |> set_optional_sections(["Arrange"])
              |> set_joined_sections(["Act", "Assert"]),
          )

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "fn() {",
            message: "the line `// Arrange` comes after the line `// Act and Assert`: put the lines in the order `// Arrange`, `// Act`, `// Assert`",
          ),
        ])
        |> or_fail_with("Expected Arrange after the joined line to be reported")
      }),
      it("names the joined line in the report of a missing line", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "cart_test", kind: Test, lines: [
            "import my_test/unit.{it}",
            "",
            "pub fn adds() {",
            "  it(\"adds\", fn() {",
            "    sum([1, 2])",
            "    |> should",
            "    |> be_equal(3)",
            "    |> or_fail_with(\"Expected 3\")",
            "  })",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            arrange_act_assert(functions: ["my_test/unit.it"], sections: [
              "Arrange",
              "Act",
              "Assert",
            ])
              |> set_optional_sections(["Arrange"])
              |> set_joined_sections(["Act", "Assert"]),
          )

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "fn() {",
            message: "this test has no lines `// Act` and `// Assert`: put `// Arrange` (when the test has it), `// Act` and `// Assert` each on a line of its own between the statements of the test, in that order, or `// Act and Assert` in place of `// Act` and `// Assert`; the test has fewer statements than lines, so give the result of the call a name with `let`, then assert on that name",
          ),
        ])
        |> or_fail_with("Expected the joined line in the guide")
      }),
      it(
        "counts a joined line as its first word when the team joins nothing",
        fn() {
          // Arrange
          let sample =
            create_kit_sample_with(name: "cart_test", kind: Test, lines: [
              "import my_test/unit.{it}",
              "",
              "pub fn adds() {",
              "  it(\"adds\", fn() {",
              "    // Act and Assert",
              "    sum([1, 2])",
              "    |> should",
              "    |> be_equal(3)",
              "    |> or_fail_with(\"Expected 3\")",
              "  })",
              "}",
            ])

          // Act
          let problems =
            run_rule(
              sample,
              arrange_act_assert(functions: ["my_test/unit.it"], sections: [
                "Arrange",
                "Act",
                "Assert",
              ])
                |> set_optional_sections(["Arrange"]),
            )

          // Assert
          problems
          |> should
          |> have_problems([
            create_expected_problem(
              at: "fn() {",
              message: "this test has no line `// Assert`: put `// Arrange` (when the test has it), `// Act` and `// Assert` each on a line of its own between the statements of the test, in that order; the test has fewer statements than lines, so give the result of the call a name with `let`, then assert on that name",
            ),
          ])
          |> or_fail_with("Expected the joined line to count only as Act")
        },
      ),
      it("joins no word that has no joined neighbour", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "cart_test", kind: Test, lines: [
            "import my_test/unit.{it}",
            "",
            "pub fn adds() {",
            "  it(\"adds\", fn() {",
            "    // Act and Assert",
            "    sum([1, 2])",
            "    |> should",
            "    |> be_equal(3)",
            "    |> or_fail_with(\"Expected 3\")",
            "  })",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            arrange_act_assert(functions: ["my_test/unit.it"], sections: [
              "Arrange",
              "Act",
              "Assert",
            ])
              |> set_optional_sections(["Arrange"])
              |> set_joined_sections(["Arrange", "Assert"]),
          )

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "fn() {",
            message: "this test has no line `// Assert`: put `// Arrange` (when the test has it), `// Act` and `// Assert` each on a line of its own between the statements of the test, in that order; the test has fewer statements than lines, so give the result of the call a name with `let`, then assert on that name",
          ),
        ])
        |> or_fail_with("Expected Arrange and Assert to join nothing")
      }),
    ]),
    // The settings of Tests.ArrangeActAssert that a team reads back.
    group("the sections of Tests.ArrangeActAssert", [
      it("gives the optional sections that set_optional_sections set", fn() {
        // Arrange
        let rule = create_optional_rule()

        // Act
        let words = get_optional(rule)

        // Assert
        words
        |> should
        |> be_equal(["Arrange"])
        |> or_fail_with("Expected Arrange")
      }),
      it("gives no optional section for a rule that set none", fn() {
        // Arrange
        let rule =
          arrange_act_assert(functions: ["my_test/unit.it"], sections: [
            "Arrange",
            "Act",
            "Assert",
          ])

        // Act
        let words = get_optional_sections(rule)

        // Assert
        words
        |> should
        |> be_equal([])
        |> or_fail_with("Expected no optional section")
      }),
      it("gives the joined sections that set_joined_sections set", fn() {
        // Arrange
        let rule = create_joined_rule()

        // Act
        let words = get_joined(rule)

        // Assert
        words
        |> should
        |> be_equal(["Act", "Assert"])
        |> or_fail_with("Expected Act and Assert")
      }),
      it("gives no joined section for a rule that set none", fn() {
        // Arrange
        let rule =
          arrange_act_assert(functions: ["my_test/unit.it"], sections: [
            "Arrange",
            "Act",
            "Assert",
          ])

        // Act
        let words = get_joined_sections(rule)

        // Assert
        words
        |> should
        |> be_equal([])
        |> or_fail_with("Expected no joined section")
      }),
    ]),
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
          let problems = run_rule(sample, test_file_for_module())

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
        let problems = run_rule(sample, test_file_for_module())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn get_one",
            message: "this module has a public function, and no test file test/shop/internal/price_test.gleam: add the tests of the module there",
          )
          |> set_path("src/shop/internal/price.gleam"),
        ])
        |> or_fail_with(
          "Expected only the module that gleam.toml leaves public",
        )
      }),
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
          |> add_file(path: "gleam.toml", source: "name = \"shop\"\n")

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
            |> add_file(
              path: "examples/shop/gleam.toml",
              source: "name = \"shop\"\n",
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
          |> add_file(path: "gleam.toml", source: "name = \"shop\"\n")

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
          |> add_file(path: "gleam.toml", source: "name = \"shop\"\n")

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
          |> add_file(path: "gleam.toml", source: "name = \"shop\"\n")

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
          |> add_file(path: "gleam.toml", source: "name = \"shop\"\n")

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
          |> add_file(path: "gleam.toml", source: "name = \"shop\"\n")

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
          |> add_file(path: "gleam.toml", source: "name = \"shop\"\n")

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
          |> add_file(path: "gleam.toml", source: "name = \"shop\"\n")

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
