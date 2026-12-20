//// The test kit: a rule runs on code in memory the same way as in a run
//// of the command, and a test passes only when the rule reported exactly
//// the problems that it expects. Each failure must name its cause.

import dream_quality.{
  EachFile, SettingBelowMinimum, set_exclude, set_include, set_input, set_name,
  set_severity,
}
import dream_quality/rules/code.{no_nested_case}
import dream_quality/rules/exceptions.{no_reason}
import dream_quality/rules/names.{no_module_prefix}
import dream_quality/sample.{
  InvalidRule, add_file, create_expected_file_problem, create_expected_problem,
  create_sample, format_problems, get_problems, run_rule, set_path,
  validate_problems,
}
import dream_quality/severity.{Off}
import dream_test/matchers.{be_equal, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/types.{EqualityFailure, MatchOk}
import dream_test/unit.{describe, group, it}
import fixtures/rules.{every_module_rule, line_rule}
import fixtures/sample_checks.{
  cart_message, expect_cart, get_failure_payload, get_mismatch_text, get_rules,
}
import fixtures/text_rules.{missing_file_rule}
import gleam/option.{Some}
import gleam/result.{is_error, is_ok, map}
import matchers/have_problems.{have_problems}

const cart_path = "src/shop/cart.gleam"

pub fn tests() -> TestSuite {
  describe("the test kit", [
    group("a test that passes", [
      it("passes a problem at the code where it starts", fn() {
        // Arrange
        let sample =
          create_sample(path: cart_path, source: "pub fn cart_total() { 1 }")

        // Act
        let run = run_rule(sample, no_module_prefix())

        // Assert
        run
        |> should
        |> have_problems([expect_cart("pub fn cart_total")])
        |> or_fail_with("Expected one problem on cart_total")
      }),
      it("passes no problem for correct code", fn() {
        // Arrange
        let sample =
          create_sample(path: cart_path, source: "pub fn get_total() { 1 }")

        // Act
        let run = run_rule(sample, no_module_prefix())

        // Assert
        run
        |> should
        |> have_problems([])
        |> or_fail_with("Expected no problem")
      }),
      it("runs a rule on an empty file", fn() {
        // Arrange
        let sample = create_sample(path: cart_path, source: "")

        // Act
        let run = run_rule(sample, no_module_prefix())

        // Assert
        run
        |> should
        |> have_problems([])
        |> or_fail_with("Expected an empty file to parse and give nothing")
      }),
      it("finds the place after characters of many bytes", fn() {
        // Arrange
        let source = "pub fn name() { \"日本語 café\" }\npub fn cart_total() { 1 }"
        let sample = create_sample(path: cart_path, source:)

        // Act
        let run = run_rule(sample, no_module_prefix())

        // Assert
        run
        |> should
        |> have_problems([expect_cart("pub fn cart_total")])
        |> or_fail_with("Expected the place on line 2")
      }),
      it("passes two problems on one line in any order", fn() {
        // Arrange
        let source = "pub fn cart_a() { 1 } pub fn cart_b() { 2 }"
        let sample = create_sample(path: cart_path, source:)

        // Act
        let run = run_rule(sample, no_module_prefix())

        // Assert
        run
        |> should
        |> have_problems([
          expect_cart("pub fn cart_b"),
          expect_cart("pub fn cart_a"),
        ])
        |> or_fail_with("Expected both problems of the line")
      }),
      it("gives a rule with the input AllFiles every file", fn() {
        // Arrange
        let sample =
          create_sample(path: "src/a.gleam", source: "pub fn a() { 1 }")
          |> add_file(path: "test/b.gleam", source: "pub fn b() { 2 }")
        let seen = "seen: src/a.gleam, test/b.gleam"

        // Act
        let run = run_rule(sample, every_module_rule())

        // Assert
        run
        |> should
        |> have_problems([
          create_expected_problem(at: "pub fn a", message: seen),
          create_expected_problem(at: "pub fn b", message: seen),
        ])
        |> or_fail_with("Expected the check to see both files in one call")
      }),
      it("gives a rule with the input EachFile one file at a time", fn() {
        // Arrange
        let sample =
          create_sample(path: "src/a.gleam", source: "pub fn a() { 1 }")
          |> add_file(path: "test/b.gleam", source: "pub fn b() { 2 }")

        // Act
        let run = run_rule(sample, every_module_rule() |> set_input(EachFile))

        // Assert
        run
        |> should
        |> have_problems([
          create_expected_problem(at: "pub fn a", message: "seen: src/a.gleam"),
          create_expected_problem(at: "pub fn b", message: "seen: test/b.gleam"),
        ])
        |> or_fail_with("Expected each call to see one file")
      }),
      it("applies a nolint comment that covers the problem", fn() {
        // Arrange
        let source =
          "// nolint:Naming.NoModulePrefix -- the old name stays for callers\npub fn cart_total() { 1 }"
        let sample = create_sample(path: cart_path, source:)

        // Act
        let run = run_rule(sample, no_module_prefix())

        // Assert
        run
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the comment to cover the problem")
      }),
      it("reports a nolint comment that covers nothing", fn() {
        // Arrange
        let source =
          "// nolint:Naming.NoModulePrefix -- the old name stays for callers\npub fn get_total() { 1 }"
        let sample = create_sample(path: cart_path, source:)

        // Act
        let run = run_rule(sample, no_module_prefix())

        // Assert
        run
        |> should
        |> have_problems([
          create_expected_problem(
            at: "// nolint",
            message: "this exception covers no problem of Naming.NoModulePrefix on line 2: remove it",
          ),
        ])
        |> or_fail_with("Expected Exceptions.Unused")
      }),
      it("reports only in a file that the exclude of the rule leaves in", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "src/cart.gleam",
            source: "pub fn cart_total() { 1 }",
          )
          |> add_file(
            path: "src/old/cart.gleam",
            source: "pub fn cart_total() { 1 }",
          )
        let rule = no_module_prefix() |> set_exclude(["src/old/**"])

        // Act
        let run = run_rule(sample, rule)

        // Assert
        run
        |> should
        |> have_problems([
          expect_cart("pub fn cart_total") |> set_path("src/cart.gleam"),
        ])
        |> or_fail_with("Expected no problem in src/old")
      }),
      it("reports only in a file that the include of the rule names", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "src/cart.gleam",
            source: "pub fn cart_total() { 1 }",
          )
          |> add_file(
            path: "src/old/cart.gleam",
            source: "pub fn cart_total() { 1 }",
          )
        let rule = no_module_prefix() |> set_include(["src/old/**"])

        // Act
        let run = run_rule(sample, rule)

        // Assert
        run
        |> should
        |> have_problems([
          expect_cart("pub fn cart_total") |> set_path("src/old/cart.gleam"),
        ])
        |> or_fail_with("Expected a problem in src/old only")
      }),
      it("runs a rule with an exclude that matches no file of the sample", fn() {
        // Arrange
        let sample =
          create_sample(path: cart_path, source: "pub fn cart_total() { 1 }")
        let rule = no_module_prefix() |> set_exclude(["src/generated/**"])

        // Act
        let run = run_rule(sample, rule)

        // Assert
        run
        |> should
        |> have_problems([expect_cart("pub fn cart_total")])
        |> or_fail_with("Expected the pattern to leave the file in")
      }),
      it("reports a copy of a rule under its own name", fn() {
        // Arrange
        let sample =
          create_sample(path: cart_path, source: "pub fn cart_total() { 1 }")
        let rule = no_module_prefix() |> set_name("Team.NoCartPrefix")

        // Act
        let names =
          run_rule(sample, rule)
          |> map(get_problems)
          |> map(get_rules)

        // Assert
        names
        |> should
        |> be_equal(Ok(["Team.NoCartPrefix"]))
        |> or_fail_with("Expected the name of the copy")
      }),
      it("runs a rule of the exceptions alone", fn() {
        // Arrange
        let source = "// nolint:Exceptions.NoReason\npub fn get_total() { 1 }"
        let sample = create_sample(path: cart_path, source:)

        // Act
        let names =
          run_rule(sample, no_reason())
          |> map(get_problems)
          |> map(get_rules)

        // Assert
        names
        |> should
        |> be_equal(Ok(["Exceptions.NoReason"]))
        |> or_fail_with("Expected only the problem of the comment")
      }),
    ]),
    group("a test that fails", [
      it(
        "fails when the rule reports a problem that the test does not expect",
        fn() {
          // Arrange
          let run =
            run_rule(
              create_sample(
                path: cart_path,
                source: "pub fn cart_a() { 1 } pub fn cart_b() { 2 }",
              ),
              no_module_prefix(),
            )

          // Act
          let text = get_mismatch_text(run, [expect_cart("pub fn cart_a")])

          // Assert
          text
          |> should
          |> be_equal(Error(
            "Expected:\nsrc/shop/cart.gleam:1:1  pub fn cart_a() { 1 } pub fn cart_b() { 2 }\n    "
            <> cart_message
            <> "\nReported:\nsrc/shop/cart.gleam:1:1  pub fn cart_a() { 1 } pub fn cart_b() { 2 }\n    "
            <> cart_message
            <> "\nsrc/shop/cart.gleam:1:23  pub fn cart_b() { 2 }\n    "
            <> cart_message,
          ))
          |> or_fail_with("Expected the extra problem in the text")
        },
      ),
      it("fails when the rule reports nothing", fn() {
        // Arrange
        let run =
          run_rule(
            create_sample(path: cart_path, source: "pub fn get_total() { 1 }"),
            no_module_prefix(),
          )

        // Act
        let text =
          get_mismatch_text(run, [
            create_expected_problem(
              at: "pub fn get_total",
              message: cart_message,
            ),
          ])

        // Assert
        text
        |> should
        |> be_equal(Error(
          "Expected:\nsrc/shop/cart.gleam:1:1  pub fn get_total() { 1 }\n    "
          <> cart_message
          <> "\nReported:\nno problems",
        ))
        |> or_fail_with("Expected no problems in the text")
      }),
      it("fails when the message is not the same", fn() {
        // Arrange
        let run =
          run_rule(
            create_sample(path: cart_path, source: "pub fn cart_total() { 1 }"),
            no_module_prefix(),
          )

        // Act
        let outcome =
          validate_problems(run, [
            create_expected_problem(
              at: "pub fn cart_total",
              message: "repeats cart",
            ),
          ])

        // Assert
        outcome
        |> is_error
        |> should
        |> be_equal(True)
        |> or_fail_with("Expected a wrong message to fail")
      }),
      it("fails when the place is not the same", fn() {
        // Arrange
        let run =
          run_rule(
            create_sample(path: cart_path, source: "pub fn cart_total() { 1 }"),
            no_module_prefix(),
          )

        // Act
        let outcome = validate_problems(run, [expect_cart("cart_total")])

        // Assert
        outcome
        |> is_error
        |> should
        |> be_equal(True)
        |> or_fail_with(
          "Expected the name, which is not where the problem starts, to fail",
        )
      }),
      it("fails when the test expects one problem two times", fn() {
        // Arrange
        let run =
          run_rule(
            create_sample(path: cart_path, source: "pub fn cart_total() { 1 }"),
            no_module_prefix(),
          )

        // Act
        let outcome =
          validate_problems(run, [
            expect_cart("pub fn cart_total"),
            expect_cart("pub fn cart_total"),
          ])

        // Assert
        outcome
        |> is_error
        |> should
        |> be_equal(True)
        |> or_fail_with(
          "Expected a problem reported one time to count one time",
        )
      }),
      it("fails when the text of the place is not in the sample", fn() {
        // Arrange
        let run =
          run_rule(
            create_sample(path: cart_path, source: "pub fn cart_total() { 1 }"),
            no_module_prefix(),
          )

        // Act
        let text = get_mismatch_text(run, [expect_cart("pub fn cart_sum")])

        // Assert
        text
        |> should
        |> be_equal(Error(
          "The sample does not have the text \"pub fn cart_sum\". Write the code where the problem starts.\nReported:\nsrc/shop/cart.gleam:1:1  pub fn cart_total() { 1 }\n    "
          <> cart_message,
        ))
        |> or_fail_with("Expected the text to show what the rule reported")
      }),
      it("fails when the text of the place is in the sample two times", fn() {
        // Arrange
        let sample =
          create_sample(path: cart_path, source: "pub fn cart_total() { 1 }")
          |> add_file(
            path: "src/cart.gleam",
            source: "pub fn cart_total() { 1 }",
          )
        let run = run_rule(sample, no_module_prefix())

        // Act
        let text = get_mismatch_text(run, [expect_cart("pub fn cart_total")])

        // Assert
        text
        |> should
        |> be_equal(Error(
          "The sample has the text \"pub fn cart_total\" 2 times: at src/cart.gleam:1:1, src/shop/cart.gleam:1:1. Write a longer text, or name the file with set_path.\nReported:\nsrc/cart.gleam:1:1  pub fn cart_total() { 1 }\n    "
          <> cart_message
          <> "\nsrc/shop/cart.gleam:1:1  pub fn cart_total() { 1 }\n    "
          <> cart_message,
        ))
        |> or_fail_with("Expected each place of the text")
      }),
      it("fails when two places of the text overlap", fn() {
        // Arrange
        let run =
          run_rule(
            create_sample(
              path: cart_path,
              source: "pub fn cart_total() { 111 }",
            ),
            no_module_prefix(),
          )

        // Act
        let text =
          get_mismatch_text(run, [
            create_expected_problem(at: "11", message: cart_message)
            |> set_path(cart_path),
          ])

        // Assert
        text
        |> should
        |> be_equal(Error(
          "The sample has the text \"11\" in src/shop/cart.gleam 2 times: at src/shop/cart.gleam:1:23, src/shop/cart.gleam:1:24. Write a longer text, or name the file with set_path.\nReported:\nsrc/shop/cart.gleam:1:1  pub fn cart_total() { 111 }\n    "
          <> cart_message,
        ))
        |> or_fail_with("Expected an overlapping text to be unclear")
      }),
      it("fails when the path names no file of the sample", fn() {
        // Arrange
        let run =
          run_rule(
            create_sample(path: cart_path, source: "pub fn cart_total() { 1 }"),
            no_module_prefix(),
          )

        // Act
        let text =
          get_mismatch_text(run, [
            expect_cart("pub fn cart_total") |> set_path("src/cart.gleam"),
          ])

        // Assert
        text
        |> should
        |> be_equal(Error(
          "The sample does not have the text \"pub fn cart_total\" in src/cart.gleam. Write the code where the problem starts.\nReported:\nsrc/shop/cart.gleam:1:1  pub fn cart_total() { 1 }\n    "
          <> cart_message,
        ))
        |> or_fail_with("Expected the path in the text")
      }),
      it("shows a line of code without its carriage return", fn() {
        // Arrange
        let source = "pub fn get_tax() { 1 }\r\npub fn get_total() { 1 }\r\n"
        let run =
          run_rule(create_sample(path: cart_path, source:), no_module_prefix())

        // Act
        let text = get_mismatch_text(run, [expect_cart("pub fn get_total")])

        // Assert
        text
        |> should
        |> be_equal(Error(
          "Expected:\nsrc/shop/cart.gleam:2:1  pub fn get_total() { 1 }\n    "
          <> cart_message
          <> "\nReported:\nno problems",
        ))
        |> or_fail_with("Expected the code with no carriage return")
      }),
      it("fails when the text of the place is empty", fn() {
        // Arrange
        let run =
          run_rule(
            create_sample(path: cart_path, source: "pub fn cart_total() { 1 }"),
            no_module_prefix(),
          )

        // Act
        let text = get_mismatch_text(run, [expect_cart("")])

        // Assert
        text
        |> should
        |> be_equal(Error(
          "The text of an expected problem is empty. Write the code where the problem starts.",
        ))
        |> or_fail_with("Expected an empty text to fail")
      }),
    ]),
    group("a rule that does not run", [
      it("fails a test that expects nothing when the rule is off", fn() {
        // Arrange
        let run =
          run_rule(
            create_sample(path: cart_path, source: "pub fn cart_total() { 1 }"),
            no_module_prefix() |> set_severity(Off),
          )

        // Act
        let text = get_mismatch_text(run, [])

        // Assert
        text
        |> should
        |> be_equal(Error(
          "The rule did not run: Naming.NoModulePrefix is off: give it the severity Error or Warn to test it",
        ))
        |> or_fail_with("Expected an off rule to fail")
      }),
      it("refuses a setting below its least value", fn() {
        // Arrange
        let sample =
          create_sample(path: cart_path, source: "pub fn get_total() { 1 }")

        // Act
        let run =
          run_rule(sample, no_nested_case(max_depth: 0))
          |> map(get_problems)

        // Assert
        run
        |> should
        |> be_equal(
          Error(
            InvalidRule([
              SettingBelowMinimum(
                rule: "Lint.NoNestedCase",
                setting: "max_depth",
                value: 0,
                minimum: 1,
              ),
            ]),
          ),
        )
        |> or_fail_with("Expected the problem of the setting")
      }),
      it("names the problem of the rule in the text", fn() {
        // Arrange
        let run =
          run_rule(
            create_sample(path: cart_path, source: "pub fn get_total() { 1 }"),
            no_nested_case(max_depth: 0),
          )

        // Act
        let text = get_mismatch_text(run, [])

        // Assert
        text
        |> should
        |> be_equal(Error(
          "The rule did not run: Lint.NoNestedCase: max_depth is 0, the least it can be is 1",
        ))
        |> or_fail_with("Expected the text of the run")
      }),
      it("fails when the rule covers no file of the sample", fn() {
        // Arrange
        let run =
          run_rule(
            create_sample(path: cart_path, source: "pub fn cart_total() { 1 }"),
            no_module_prefix() |> set_exclude(["src/**"]),
          )

        // Act
        let text = get_mismatch_text(run, [])

        // Assert
        text
        |> should
        |> be_equal(Error(
          "The rule did not run: Naming.NoModulePrefix covers no file of the sample: check its include and exclude, and the paths of the sample",
        ))
        |> or_fail_with("Expected a rule that covers nothing to fail")
      }),
      it("fails when the include of the rule names no file of the sample", fn() {
        // Arrange
        let run =
          run_rule(
            create_sample(path: cart_path, source: "pub fn cart_total() { 1 }"),
            no_module_prefix() |> set_include(["dev/**"]),
          )

        // Act
        let text = get_mismatch_text(run, [])

        // Assert
        text
        |> should
        |> be_equal(Error(
          "The rule did not run: Naming.NoModulePrefix covers no file of the sample: check its include and exclude, and the paths of the sample",
        ))
        |> or_fail_with("Expected an include of nothing to fail")
      }),
      it("fails when a file does not parse", fn() {
        // Arrange
        let sample =
          create_sample(path: cart_path, source: "pub fn cart_total() { 1 }")
          |> add_file(path: "src/broken.gleam", source: "pub fn broken( {")
        let run = run_rule(sample, no_module_prefix())

        // Act
        let text = get_mismatch_text(run, [])

        // Assert
        text
        |> should
        |> be_equal(Error(
          "The rule did not run: src/broken.gleam:1:16: could not parse: unexpected token \"{\"",
        ))
        |> or_fail_with("Expected the place where the parser stopped")
      }),
      it("fails when the rule reports a place that is not in its file", fn() {
        // Arrange
        let run =
          run_rule(
            create_sample(path: cart_path, source: "pub fn get_total() { 1 }"),
            line_rule(0),
          )

        // Act
        let text = get_mismatch_text(run, [])

        // Assert
        text
        |> should
        |> be_equal(Error(
          "The rule did not run: src/shop/cart.gleam: Test.Line reported the line 0, which is not a place in the file: correct the check of the rule",
        ))
        |> or_fail_with("Expected a place outside the file to fail")
      }),
      it("refuses two files with the same path", fn() {
        // Arrange
        let sample =
          create_sample(path: cart_path, source: "pub fn a() { 1 }")
          |> add_file(path: cart_path, source: "pub fn b() { 2 }")

        // Act
        let text = get_mismatch_text(run_rule(sample, no_module_prefix()), [])

        // Assert
        text
        |> should
        |> be_equal(Error(
          "The rule did not run: the sample has two files at src/shop/cart.gleam: give each file its own path",
        ))
        |> or_fail_with("Expected two equal paths to fail")
      }),
      it("refuses the path \"\"", fn() {
        // Arrange
        let sample = create_sample(path: "", source: "pub fn a() { 1 }")

        // Act
        let text = get_mismatch_text(run_rule(sample, no_module_prefix()), [])

        // Assert
        text
        |> should
        |> be_equal(Error(
          "The rule did not run: the path \"\" is not a path in a package: give a relative path with no empty, . or .. part, such as src/shop/cart.gleam or gleam.toml",
        ))
        |> or_fail_with("Expected the path to be refused")
      }),
      it("refuses the path \"/src/cart.gleam\"", fn() {
        // Arrange
        let sample =
          create_sample(path: "/src/cart.gleam", source: "pub fn a() { 1 }")

        // Act
        let text = get_mismatch_text(run_rule(sample, no_module_prefix()), [])

        // Assert
        text
        |> should
        |> be_equal(Error(
          "The rule did not run: the path \"/src/cart.gleam\" is not a path in a package: give a relative path with no empty, . or .. part, such as src/shop/cart.gleam or gleam.toml",
        ))
        |> or_fail_with("Expected the path to be refused")
      }),
      it("refuses the path \"src/../cart.gleam\"", fn() {
        // Arrange
        let sample =
          create_sample(path: "src/../cart.gleam", source: "pub fn a() { 1 }")

        // Act
        let text = get_mismatch_text(run_rule(sample, no_module_prefix()), [])

        // Assert
        text
        |> should
        |> be_equal(Error(
          "The rule did not run: the path \"src/../cart.gleam\" is not a path in a package: give a relative path with no empty, . or .. part, such as src/shop/cart.gleam or gleam.toml",
        ))
        |> or_fail_with("Expected the path to be refused")
      }),
      it("refuses the path \"./src/cart.gleam\"", fn() {
        // Arrange
        let sample =
          create_sample(path: "./src/cart.gleam", source: "pub fn a() { 1 }")

        // Act
        let text = get_mismatch_text(run_rule(sample, no_module_prefix()), [])

        // Assert
        text
        |> should
        |> be_equal(Error(
          "The rule did not run: the path \"./src/cart.gleam\" is not a path in a package: give a relative path with no empty, . or .. part, such as src/shop/cart.gleam or gleam.toml",
        ))
        |> or_fail_with("Expected the path to be refused")
      }),
      it("refuses the path \"src//cart.gleam\"", fn() {
        // Arrange
        let sample =
          create_sample(path: "src//cart.gleam", source: "pub fn a() { 1 }")

        // Act
        let text = get_mismatch_text(run_rule(sample, no_module_prefix()), [])

        // Assert
        text
        |> should
        |> be_equal(Error(
          "The rule did not run: the path \"src//cart.gleam\" is not a path in a package: give a relative path with no empty, . or .. part, such as src/shop/cart.gleam or gleam.toml",
        ))
        |> or_fail_with("Expected the path to be refused")
      }),
      it("refuses the path \"src/.gleam\"", fn() {
        // Arrange
        let sample =
          create_sample(path: "src/.gleam", source: "pub fn a() { 1 }")

        // Act
        let text = get_mismatch_text(run_rule(sample, no_module_prefix()), [])

        // Assert
        text
        |> should
        |> be_equal(Error(
          "The rule did not run: the path \"src/.gleam\" is not a path in a package: give a relative path with no empty, . or .. part, such as src/shop/cart.gleam or gleam.toml",
        ))
        |> or_fail_with("Expected the path to be refused")
      }),
      it("refuses the path \"src\\cart.gleam\"", fn() {
        // Arrange
        let sample =
          create_sample(path: "src\\cart.gleam", source: "pub fn a() { 1 }")

        // Act
        let text = get_mismatch_text(run_rule(sample, no_module_prefix()), [])

        // Assert
        text
        |> should
        |> be_equal(Error(
          "The rule did not run: the path \"src\\cart.gleam\" is not a path in a package: give a relative path with no empty, . or .. part, such as src/shop/cart.gleam or gleam.toml",
        ))
        |> or_fail_with("Expected the path to be refused")
      }),
      it("refuses the path \".gleam\"", fn() {
        // Arrange
        let sample = create_sample(path: ".gleam", source: "pub fn a() { 1 }")

        // Act
        let text = get_mismatch_text(run_rule(sample, no_module_prefix()), [])

        // Assert
        text
        |> should
        |> be_equal(Error(
          "The rule did not run: the path \".gleam\" is not a path in a package: give a relative path with no empty, . or .. part, such as src/shop/cart.gleam or gleam.toml",
        ))
        |> or_fail_with("Expected the path to be refused")
      }),
    ]),
    group("the matcher", [
      it("shows the expected and the reported problems as a diff", fn() {
        // Arrange
        let run =
          run_rule(
            create_sample(path: cart_path, source: "pub fn get_total() { 1 }"),
            no_module_prefix(),
          )

        // Act
        let matched =
          MatchOk(run)
          |> have_problems([
            create_expected_problem(
              at: "pub fn get_total",
              message: cart_message,
            ),
          ])

        // Assert
        matched
        |> get_failure_payload
        |> should
        |> be_equal(
          Ok(
            Some(EqualityFailure(
              actual: "no problems",
              expected: "src/shop/cart.gleam:1:1  pub fn get_total() { 1 }\n    "
                <> cart_message,
            )),
          ),
        )
        |> or_fail_with("Expected an equality failure")
      }),
    ]),
    group("the text of problems", [
      it("says no problems for an empty list", fn() {
        // Arrange
        let problems = []

        // Act
        let text = format_problems(problems)

        // Assert
        text
        |> should
        |> be_equal("no problems")
        |> or_fail_with("Expected no problems")
      }),
      it("shows a problem about a whole file with its path alone", fn() {
        // Arrange
        let sample = create_sample(path: "README.md", source: "# Shop\n")

        // Act
        let text =
          run_rule(sample, missing_file_rule(["LICENSE"]))
          |> map(get_problems)
          |> map(format_problems)

        // Assert
        text
        |> should
        |> be_equal(Ok("LICENSE\n    no LICENSE"))
        |> or_fail_with("Expected the path and the message")
      }),
    ]),
    group("a problem about a whole file", [
      it("passes the expected file problem of a missing file", fn() {
        // Arrange
        let sample =
          create_sample(path: "src/a.gleam", source: "pub fn a() { 1 }\n")

        // Act
        let checked =
          run_rule(sample, missing_file_rule(["LICENSE"]))
          |> validate_problems([
            create_expected_file_problem(path: "LICENSE", message: "no LICENSE"),
          ])

        // Assert
        checked
        |> should
        |> be_equal(Ok(Nil))
        |> or_fail_with("Expected the missing file to match")
      }),
      it("fails an expected file problem with another message", fn() {
        // Arrange
        let sample =
          create_sample(path: "src/a.gleam", source: "pub fn a() { 1 }\n")

        // Act
        let checked =
          run_rule(sample, missing_file_rule(["LICENSE"]))
          |> validate_problems([
            create_expected_file_problem(path: "LICENSE", message: "other"),
          ])
          |> is_ok

        // Assert
        checked
        |> should
        |> be_equal(False)
        |> or_fail_with("Expected another message to fail")
      }),
      it("fails an expected file problem for a file that the sample has", fn() {
        // Arrange
        let sample =
          create_sample(path: "src/a.gleam", source: "pub fn a() { 1 }\n")

        // Act
        let checked =
          run_rule(sample, missing_file_rule(["LICENSE"]))
          |> validate_problems([
            create_expected_file_problem(
              path: "src/a.gleam",
              message: "no LICENSE",
            ),
          ])
          |> is_ok

        // Assert
        checked
        |> should
        |> be_equal(False)
        |> or_fail_with("Expected another path to fail")
      }),
      it("reports no missing file that the sample has", fn() {
        // Arrange
        let sample = create_sample(path: "LICENSE", source: "MIT\n")

        // Act
        let checked =
          run_rule(sample, missing_file_rule(["LICENSE"]))
          |> validate_problems([])

        // Assert
        checked
        |> should
        |> be_equal(Ok(Nil))
        |> or_fail_with("Expected the file of the sample to count as there")
      }),
    ]),
  ])
}
