//// Rule settings are the labelled arguments of the function that makes the
//// rule. The check reads the same value that `explain` and SARIF show.
//// What the compiler cannot catch, a value out of range, two rules with
//// one name, an input the rule does not allow or a pattern that matches no
//// file, stops the run with exit code 2.
////
//// A setting of the wrong type, a misspelled setting and a setting of
//// another rule do not compile, so no test here can state them.

import dream_quality.{
  AllFiles, DuplicateRule, EachFile, InputNotAllowed, InvalidRuleName,
  NoRuleToSet, SettingBelowMinimum, SettingDefaultBelowMinimum, get_name,
  set_allowed_inputs, set_exclude, set_include, set_input, set_int, set_name,
  set_severity, validate_rules,
}
import dream_quality/reporter.{create_sarif_reporter}
import dream_quality/rules/code.{few_parameters, no_nested_case}
import dream_quality/rules/names.{no_module_prefix}
import dream_quality/sample.{create_expected_problem, run_rule}
import dream_quality/severity.{Off, Warn}
import dream_quality/standards.{
  add_rule, get_rules, set_paths as set_run_paths, set_root, set_rule,
  validate_standards,
}
import dream_test/matchers.{be_equal, be_ok, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, group, it}
import fixtures/commands.{
  Limit, LimitRule, NamedFewParameters, RulesStandards, Size,
}
import fixtures/expected.{nested_source}
import fixtures/golden_files.{read_golden_sarif}
import fixtures/projects.{create_package_with}
import fixtures/rule_sets.{create_standards_with, get_core_rules}
import fixtures/rules.{
  limit_rule, limit_setting, low_default_setting, size_setting,
}
import fixtures/snapshots.{create_kit_sample}
import gleam/list.{append, map}
import matchers/exit_code.{exit_code}
import matchers/have_problems.{have_problems}
import matchers/output.{output}
import matchers/run_cli_in.{run_cli_in}
import matchers/run_reporter.{run_reporter}
import matchers/run_terminal.{run_terminal}
import matchers/sarif_value.{sarif_value}
import snippets/all_files_rule.{tested_module}

const deep_source =
  "pub fn grade(score: Int) -> String {
  case score {
    1 -> case score {
      2 -> case score {
        _ -> \"low\"
      }
      _ -> \"mid\"
    }
    _ -> \"high\"
  }
}
"

const parameters_source =
  "pub fn add(a: Int, b: Int, c: Int) -> Int {
  a + b + c
}

pub fn add_labelled(a: Int, to b: Int, and c: Int) -> Int {
  a + b + c
}

fn add_private(a: Int, b: Int, c: Int) -> Int {
  a + b + c
}
"

const nested_message = "case nested inside case, factor it into a helper"

pub fn tests() -> TestSuite {
  describe("rule settings", [
    group("the most levels of case", [
      it("reports every case below the first level by default", fn() {
        // Arrange
        let root =
          create_package_with("depth-default", [
            #("src/grade.gleam", deep_source),
          ])

        // Act
        let result =
          create_standards_with(get_core_rules())
          |> set_root(root)
          |> should
          |> run_terminal()

        // Assert
        result
        |> output()
        |> be_equal(
          "Lint.NoNestedCase, 2 errors\n"
          <> root
          <> "/src/grade.gleam:3:10: [Lint.NoNestedCase] "
          <> nested_message
          <> "\n"
          <> root
          <> "/src/grade.gleam:4:12: [Lint.NoNestedCase] "
          <> nested_message
          <> "\n\n2 problems.",
        )
        |> or_fail_with("Expected both nested cases with the default depth")
      }),
      it("reports only the cases deeper than a depth of 2", fn() {
        // Arrange
        let root =
          create_package_with("depth-two", [#("src/grade.gleam", deep_source)])

        // Act
        let result =
          create_standards_with([no_nested_case(max_depth: 2)])
          |> set_root(root)
          |> should
          |> run_terminal()

        // Assert
        result
        |> output()
        |> be_equal(
          "Lint.NoNestedCase, 1 error\n"
          <> root
          <> "/src/grade.gleam:4:12: [Lint.NoNestedCase] "
          <> nested_message
          <> "\n\n1 problem.",
        )
        |> or_fail_with("Expected only the third level")
      }),
      it("reports nothing when the depth covers every level", fn() {
        // Arrange
        let snapshot = create_kit_sample([deep_source])

        // Act
        let result =
          snapshot
          |> run_rule(no_nested_case(max_depth: 3))

        // Assert
        result
        |> should
        |> have_problems([])
        |> or_fail_with("Expected three levels to pass a depth of 3")
      }),
      it("counts the levels of each function on its own", fn() {
        // Arrange: two functions, each with one case inside another.
        let snapshot =
          create_kit_sample([
            nested_source,
            "\npub fn other(x: Int) -> Int {\n  case x {\n    1 -> case x {\n      _ -> 2\n    }\n    _ -> 3\n  }\n}\n",
          ])

        // Act
        let result =
          snapshot
          |> run_rule(no_nested_case(max_depth: 2))

        // Assert
        result
        |> should
        |> have_problems([])
        |> or_fail_with(
          "Expected the depth of one function not to add to the other's",
        )
      }),
      it("counts a case in the subject of a case as one level down", fn() {
        // Arrange
        let snapshot =
          create_kit_sample([
            "pub fn pick(x: Int) -> Int {\n  case case x { _ -> x } {\n    _ -> case x { _ -> 1 }\n  }\n}\n",
          ])

        // Act
        let result =
          snapshot
          |> run_rule(no_nested_case(max_depth: 2))

        // Assert
        result
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the subject and the clause each at level 2")
      }),
      it("refuses a depth of 0 before it reads a file", fn() {
        // Act
        let result =
          create_standards_with([no_nested_case(max_depth: 0)])
          |> set_root("build/no-such-folder")
          |> should
          |> run_terminal()

        // Assert
        result
        |> output()
        |> be_equal(
          "Lint.NoNestedCase: max_depth is 0, the least it can be is 1",
        )
        |> or_fail_with(
          "Expected the value out of range, and no read of the path",
        )
      }),
      it("exits 2 for a negative depth", fn() {
        // Arrange
        let root =
          create_package_with("depth-negative", [
            #("src/grade.gleam", nested_source),
          ])

        // Act
        let result =
          create_standards_with([no_nested_case(max_depth: -1)])
          |> set_root(root)
          |> should
          |> run_terminal()

        // Assert
        result
        |> exit_code()
        |> be_equal(2)
        |> or_fail_with("Expected a negative depth to stop the run")
      }),
    ]),
    group("the most parameters without a label", [
      it("reports each function with more unlabelled parameters than 2", fn() {
        // Arrange
        let root =
          create_package_with("parameters-two", [
            #("src/math.gleam", parameters_source),
          ])

        // Act
        let result =
          create_standards_with([few_parameters(max_unlabelled: 2)])
          |> set_root(root)
          |> should
          |> run_terminal()

        // Assert
        result
        |> output()
        |> be_equal(
          "Functions.FewParameters, 2 errors\n"
          <> root
          <> "/src/math.gleam:1:1: [Functions.FewParameters] add has 3 parameters without a label, the most is 2: label them, or take a record\n"
          <> root
          <> "/src/math.gleam:9:1: [Functions.FewParameters] add_private has 3 parameters without a label, the most is 2: label them, or take a record\n\n2 problems.",
        )
        |> or_fail_with(
          "Expected the public and the private function, and not the labelled one",
        )
      }),
      it("reports nothing when the most is the count", fn() {
        // Arrange
        let snapshot = create_kit_sample([parameters_source])

        // Act
        let result =
          snapshot
          |> run_rule(few_parameters(max_unlabelled: 3))

        // Assert
        result
        |> should
        |> have_problems([])
        |> or_fail_with("Expected 3 unlabelled parameters to pass a most of 3")
      }),
      it("reports every unlabelled parameter when the most is 0", fn() {
        // Arrange
        let snapshot = create_kit_sample([parameters_source])

        // Act
        let result =
          snapshot
          |> run_rule(few_parameters(max_unlabelled: 0))

        // Assert
        result
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn add(a: Int, b: Int, c: Int) -> Int {",
            message: "add has 3 parameters without a label, the most is 0: label them, or take a record",
          ),
          create_expected_problem(
            at: "pub fn add_labelled(a: Int, to b: Int, and c: Int) -> Int {",
            message: "add_labelled has 1 parameters without a label, the most is 0: label them, or take a record",
          ),
          create_expected_problem(
            at: "fn add_private(a: Int, b: Int, c: Int) -> Int {",
            message: "add_private has 3 parameters without a label, the most is 0: label them, or take a record",
          ),
        ])
        |> or_fail_with("Expected the one unlabelled parameter to count at 0")
      }),
      it("leaves a function with no parameters alone at 0", fn() {
        // Arrange
        let snapshot =
          create_kit_sample(["pub fn get_one() -> Int {\n  1\n}\n"])

        // Act
        let result =
          snapshot
          |> run_rule(few_parameters(max_unlabelled: 0))

        // Assert
        result
        |> should
        |> have_problems([])
        |> or_fail_with("Expected no problem for no parameters")
      }),
      it("refuses a negative most before it reads a file", fn() {
        // Act
        let result =
          create_standards_with([few_parameters(max_unlabelled: -1)])
          |> set_root("build/no-such-folder")
          |> should
          |> run_terminal()

        // Assert
        result
        |> output()
        |> be_equal(
          "Functions.FewParameters: max_unlabelled is -1, the least it can be is 0",
        )
        |> or_fail_with("Expected the value out of range")
      }),
    ]),
    group("the value the check reads", [
      it(
        "gives the check the default of a setting that the rule never set",
        fn() {
          // Arrange
          let snapshot =
            create_kit_sample(["pub fn get_one() -> Int {\n  1\n}\n"])

          // Act
          let result =
            snapshot
            |> run_rule(limit_rule())

          // Assert
          result
          |> should
          |> have_problems([
            create_expected_problem(
              at: "pub fn get_one() -> Int {",
              message: "limit 7, size 1",
            ),
          ])
          |> or_fail_with("Expected the defaults of both settings")
        },
      ),
      it("gives the check the last value of a setting set twice", fn() {
        // Arrange
        let rule =
          limit_rule()
          |> set_int(limit_setting(), 2)
          |> set_int(size_setting(), 4)
          |> set_int(limit_setting(), 5)

        // Act
        let result =
          create_kit_sample(["pub fn get_one() -> Int {\n  1\n}\n"])
          |> run_rule(rule)

        // Assert
        result
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn get_one() -> Int {",
            message: "limit 5, size 4",
          ),
        ])
        |> or_fail_with("Expected the last value of the limit")
      }),
      it("shows a setting set twice once, with the value the check reads", fn() {
        // Arrange
        let rule = LimitRule(values: [#(Size, 4), #(Limit, 2), #(Limit, 5)])

        // Act
        let result =
          ["explain", "Test.Limit"]
          |> should
          |> run_cli_in(RulesStandards(rules: [rule]))

        // Assert
        result
        |> output()
        |> be_equal(
          "Test.Limit: error, each file\n"
          <> "Names the values of its settings.\n"
          <> "size = 4: The size that the message names.\n"
          <> "limit = 5: The limit that the message names.",
        )
        |> or_fail_with("Expected each setting once, in the order first set")
      }),
      it("lets a value down to the setting's own minimum through", fn() {
        // Arrange
        let rules = [limit_rule() |> set_int(limit_setting(), -3)]

        // Act
        let problems = validate_rules(rules)

        // Assert
        problems
        |> should
        |> be_ok
        |> or_fail_with("Expected -3 to be the least the limit can be")
      }),
      it("shows each rule's settings in SARIF", fn() {
        // Arrange
        let root =
          create_package_with("settings-json", [
            #("src/a.gleam", "pub fn get_one() -> Int {\n  1\n}\n"),
            #("src/gen/b.gleam", "pub fn get_two() -> Int {\n  2\n}\n"),
            #("test/a_test.gleam", "pub fn one_test() -> Nil {\n  Nil\n}\n"),
          ])

        // Act
        let result =
          create_standards_with([
            few_parameters(max_unlabelled: 0)
              |> set_include(["src/**"])
              |> set_exclude(["src/gen/**"]),
            tested_module(),
          ])
          |> set_root(root)
          |> should
          |> run_reporter(create_sarif_reporter())

        // Assert
        result
        |> output()
        |> sarif_value()
        |> be_equal(read_golden_sarif("settings"))
        |> or_fail_with("Expected the log in test/golden/settings.sarif")
      }),
    ]),
    group("what the run checks before it reads a file", [
      it("refuses two rules with the same name", fn() {
        // Arrange
        let rules = [no_nested_case(max_depth: 1), no_nested_case(max_depth: 2)]

        // Act
        let result =
          create_standards_with(rules)
          |> set_root("build/no-such-folder")
          |> should
          |> run_terminal()

        // Assert
        result
        |> output()
        |> be_equal(
          "two rules are named Lint.NoNestedCase: replace the first with set_rule, or give one of them its own name with set_name",
        )
        |> or_fail_with("Expected the duplicate name, and no read of the path")
      }),
      it("names each extra rule with a name already in the run", fn() {
        // Arrange
        let rules = [
          no_module_prefix(),
          no_nested_case(max_depth: 1),
          no_module_prefix() |> set_severity(Off),
          no_nested_case(max_depth: 3),
          no_module_prefix(),
        ]

        // Act
        let problems = validate_rules(rules)

        // Assert
        problems
        |> should
        |> be_equal(
          Error([
            DuplicateRule("Naming.NoModulePrefix"),
            DuplicateRule("Lint.NoNestedCase"),
            DuplicateRule("Naming.NoModulePrefix"),
          ]),
        )
        |> or_fail_with("Expected one problem for each extra rule, in order")
      }),
      it("lists every problem of the rules at once, in order", fn() {
        // Arrange
        let rules = [
          tested_module() |> set_input(EachFile),
          few_parameters(max_unlabelled: -2),
          few_parameters(max_unlabelled: 1),
        ]

        // Act
        let problems = validate_rules(rules)

        // Assert
        problems
        |> should
        |> be_equal(
          Error([
            DuplicateRule("Functions.FewParameters"),
            SettingBelowMinimum(
              rule: "Functions.FewParameters",
              setting: "max_unlabelled",
              value: -2,
              minimum: 0,
            ),
            InputNotAllowed(rule: "Team.TestedModule", input: EachFile),
          ]),
        )
        |> or_fail_with("Expected the duplicate, the value and the input")
      }),
      it("refuses an input that the rule does not allow", fn() {
        // Arrange
        let rules = [tested_module() |> set_input(EachFile)]

        // Act
        let result =
          create_standards_with(rules)
          |> set_root("build/no-such-folder")
          |> should
          |> run_terminal()

        // Assert
        result
        |> output()
        |> be_equal("Team.TestedModule does not allow the input each file")
        |> or_fail_with("Expected the input the rule does not allow")
      }),
      it("names the input of all files the same way", fn() {
        // Arrange
        let rules = [
          no_nested_case(max_depth: 1)
          |> set_allowed_inputs([EachFile])
          |> set_input(AllFiles),
        ]

        // Act
        let result =
          create_standards_with(rules)
          |> set_root("build/no-such-folder")
          |> should
          |> run_terminal()

        // Assert
        result
        |> output()
        |> be_equal("Lint.NoNestedCase does not allow the input all files")
        |> or_fail_with("Expected the input of all files to be named")
      }),
      it(
        "refuses a default below the minimum of a setting that a rule sets",
        fn() {
          // Arrange
          let rules = [limit_rule() |> set_int(low_default_setting(), 5)]

          // Act
          let problems = validate_rules(rules)

          // Assert
          problems
          |> should
          |> be_equal(
            Error([
              SettingDefaultBelowMinimum(
                rule: "Test.Limit",
                setting: "floor",
                default: 0,
                minimum: 1,
              ),
            ]),
          )
          |> or_fail_with("Expected the default below the minimum")
        },
      ),
      it("does not see a setting that the rule never sets", fn() {
        // Arrange
        let rules = [limit_rule()]

        // Act
        let problems = validate_rules(rules)

        // Assert
        problems
        |> should
        |> be_ok
        |> or_fail_with("Expected a setting that is never set to be unseen")
      }),
      it("passes a default that is the minimum", fn() {
        // Arrange
        let rules = [limit_rule() |> set_int(size_setting(), 1)]

        // Act
        let problems = validate_rules(rules)

        // Assert
        problems
        |> should
        |> be_ok
        |> or_fail_with("Expected a default equal to the minimum to pass")
      }),
      it(
        "lists the default before a value that is also below the minimum",
        fn() {
          // Arrange
          let rules = [limit_rule() |> set_int(low_default_setting(), -4)]

          // Act
          let problems = validate_rules(rules)

          // Assert
          problems
          |> should
          |> be_equal(
            Error([
              SettingDefaultBelowMinimum(
                rule: "Test.Limit",
                setting: "floor",
                default: 0,
                minimum: 1,
              ),
              SettingBelowMinimum(
                rule: "Test.Limit",
                setting: "floor",
                value: -4,
                minimum: 1,
              ),
            ]),
          )
          |> or_fail_with("Expected both problems, the default first")
        },
      ),
      it("refuses the default in the standards too", fn() {
        // Arrange
        let run =
          create_standards_with([
            limit_rule() |> set_int(low_default_setting(), 5),
          ])

        // Act
        let checked = validate_standards(run)

        // Assert
        checked
        |> should
        |> be_equal(
          Error([
            SettingDefaultBelowMinimum(
              rule: "Test.Limit",
              setting: "floor",
              default: 0,
              minimum: 1,
            ),
          ]),
        )
        |> or_fail_with("Expected validate_standards to refuse the default")
      }),
      it("names the default below the minimum on the command line", fn() {
        // Arrange
        let rules = [limit_rule() |> set_int(low_default_setting(), 5)]

        // Act
        let result =
          create_standards_with(rules)
          |> set_root("build/no-such-folder")
          |> should
          |> run_terminal()

        // Assert
        result
        |> output()
        |> be_equal(
          "Test.Limit: the default of floor is 0, the least it can be is 1: give create_int_setting a default of at least the minimum",
        )
        |> or_fail_with("Expected the message of the default")
      }),
      it("stops the run with exit code 2 for a default below the minimum", fn() {
        // Arrange
        let root =
          create_package_with("exit-code-2-for-a-default-below-the-minimum", [
            #("src/shop.gleam", "pub fn get_one() -> Int {\n  1\n}\n"),
          ])
        let rules = [limit_rule() |> set_int(low_default_setting(), 5)]

        // Act
        let result =
          create_standards_with(rules)
          |> set_root(root)
          |> should
          |> run_terminal()

        // Assert
        result
        |> exit_code()
        |> be_equal(2)
        |> or_fail_with("Expected exit code 2")
      }),
      it("checks the rules even when the rule with the problem is off", fn() {
        // Arrange
        let rules = [no_nested_case(max_depth: 0) |> set_severity(Off)]

        // Act
        let result =
          create_standards_with(rules)
          |> set_root("build/no-such-folder")
          |> should
          |> run_terminal()

        // Assert
        result
        |> exit_code()
        |> be_equal(2)
        |> or_fail_with("Expected a rule that is off to be checked too")
      }),
    ]),
    group("copies of one rule", [
      it("stops the run when a copy is added without its own name", fn() {
        // Arrange: the copy for tests forgot set_name, so the run has two
        // rules named Functions.FewParameters. Neither may replace the
        // other without a word.
        let tests = ["test/**"]
        let three =
          "pub fn add(a: Int, b: Int, c: Int) -> Int {\n  a + b + c\n}\n"
        let root =
          create_package_with("copies-forgotten-name", [
            #("src/cart.gleam", three),
            #("test/cart_test.gleam", three),
          ])
        let run =
          create_standards_with(get_core_rules())
          |> add_rule(few_parameters(max_unlabelled: 2) |> set_exclude(tests))
          |> add_rule(few_parameters(max_unlabelled: 4) |> set_include(tests))

        // Act
        let result =
          run
          |> set_root(root)
          |> should
          |> run_terminal()

        // Assert
        result
        |> output()
        |> be_equal(
          "two rules are named Functions.FewParameters: replace the first with set_rule, or give one of them its own name with set_name",
        )
        |> or_fail_with("Expected the duplicate name to stop the run")
      }),
      it("stops the run when set_rule finds no rule to replace", fn() {
        // Arrange: the parameter rule is not in the defaults, so there is
        // nothing to replace, and it must not be added without a word.
        let run =
          create_standards_with(get_core_rules())
          |> set_rule(few_parameters(max_unlabelled: 2))

        // Act
        let result =
          run
          |> set_root("build/no-such-folder")
          |> should
          |> run_terminal()

        // Assert
        result
        |> output()
        |> be_equal(
          "set_rule found no rule named Functions.FewParameters to replace: add a new rule or a copy with add_rule",
        )
        |> or_fail_with("Expected the missing rule to stop the run")
      }),
      it("does not add the rule that set_rule could not place", fn() {
        // Arrange
        let run =
          create_standards_with([no_nested_case(max_depth: 1)])
          |> set_rule(no_module_prefix())

        // Act
        let names =
          run
          |> get_rules
          |> map(get_name)

        // Assert
        names
        |> should
        |> be_equal([
          "Exceptions.NoReason", "Exceptions.UnknownRule", "Exceptions.Repeated",
          "Exceptions.Unused", "Lint.NoNestedCase",
        ])
        |> or_fail_with("Expected the rule list unchanged")
      }),
      it(
        "lists a set_rule with nothing to replace before the other problems",
        fn() {
          // Arrange
          let run =
            create_standards_with([no_nested_case(max_depth: 0)])
            |> set_rule(no_module_prefix())

          // Act
          let checked = validate_standards(run)

          // Assert
          checked
          |> should
          |> be_equal(
            Error([
              NoRuleToSet("Naming.NoModulePrefix"),
              SettingBelowMinimum(
                rule: "Lint.NoNestedCase",
                setting: "max_depth",
                value: 0,
                minimum: 1,
              ),
            ]),
          )
          |> or_fail_with("Expected both problems, the missing rule first")
        },
      ),
      it("passes standards with no problem", fn() {
        // Arrange
        let run =
          create_standards_with(get_core_rules())
          |> set_rule(no_module_prefix() |> set_severity(Warn))

        // Act
        let checked = validate_standards(run)

        // Assert
        checked
        |> should
        |> be_ok
        |> or_fail_with("Expected no problem")
      }),
      it(
        "reports a set_rule with nothing to replace when nothing else is wrong",
        fn() {
          // Arrange
          let run =
            create_standards_with([])
            |> set_rule(no_module_prefix())

          // Act
          let checked = validate_standards(run)

          // Assert
          checked
          |> should
          |> be_equal(Error([NoRuleToSet("Naming.NoModulePrefix")]))
          |> or_fail_with("Expected the missing rule alone")
        },
      ),
      it("runs two copies over the same file, and both report", fn() {
        // Arrange
        let root =
          create_package_with("copies-overlap", [
            #("src/math.gleam", parameters_source),
          ])
        let rules = [
          few_parameters(max_unlabelled: 2),
          few_parameters(max_unlabelled: 0)
            |> set_name("Functions.EveryParameterLabelled")
            |> set_severity(Warn),
        ]

        // Act
        let result =
          create_standards_with(rules)
          |> set_root(root)
          |> should
          |> run_terminal()

        // Assert
        result
        |> output()
        |> be_equal(
          "Functions.EveryParameterLabelled, 3 warnings\n"
          <> root
          <> "/src/math.gleam:1:1: [Functions.EveryParameterLabelled] add has 3 parameters without a label, the most is 0: label them, or take a record\n"
          <> root
          <> "/src/math.gleam:5:1: [Functions.EveryParameterLabelled] add_labelled has 1 parameters without a label, the most is 0: label them, or take a record\n"
          <> root
          <> "/src/math.gleam:9:1: [Functions.EveryParameterLabelled] add_private has 3 parameters without a label, the most is 0: label them, or take a record\n\nFunctions.FewParameters, 2 errors\n"
          <> root
          <> "/src/math.gleam:1:1: [Functions.FewParameters] add has 3 parameters without a label, the most is 2: label them, or take a record\n"
          <> root
          <> "/src/math.gleam:9:1: [Functions.FewParameters] add_private has 3 parameters without a label, the most is 2: label them, or take a record\n\n5 problems.",
        )
        |> or_fail_with(
          "Expected each copy to report under its own name and severity",
        )
      }),
      it("orders two copies with the same message by name", fn() {
        // Arrange
        let root =
          create_package_with("copies-same-message", [
            #(
              "src/math.gleam",
              "pub fn add(a: Int, b: Int, c: Int) -> Int {\n  a + b + c\n}\n",
            ),
          ])
        let rules = [
          few_parameters(max_unlabelled: 2),
          few_parameters(max_unlabelled: 2) |> set_name("Functions.Copy"),
        ]

        // Act
        let result =
          create_standards_with(rules)
          |> set_root(root)
          |> should
          |> run_terminal()

        // Assert
        result
        |> output()
        |> be_equal(
          "Functions.Copy, 1 error\n"
          <> root
          <> "/src/math.gleam:1:1: [Functions.Copy] add has 3 parameters without a label, the most is 2: label them, or take a record\n\nFunctions.FewParameters, 1 error\n"
          <> root
          <> "/src/math.gleam:1:1: [Functions.FewParameters] add has 3 parameters without a label, the most is 2: label them, or take a record\n\n2 problems.",
        )
        |> or_fail_with("Expected both copies, in the order of their names")
      }),
      it("lets a nolint for one copy leave the other copy reporting", fn() {
        // Arrange
        let root =
          create_package_with("copies-nolint", [
            #(
              "src/math.gleam",
              "// nolint:Functions.EveryParameterLabelled -- the strict copy only\npub fn add(a: Int, b: Int, c: Int) -> Int {\n  a + b + c\n}\n",
            ),
          ])
        let rules = [
          few_parameters(max_unlabelled: 2),
          few_parameters(max_unlabelled: 0)
            |> set_name("Functions.EveryParameterLabelled"),
        ]

        // Act
        let result =
          create_standards_with(rules)
          |> set_root(root)
          |> should
          |> run_terminal()

        // Assert
        result
        |> output()
        |> be_equal(
          "Functions.FewParameters, 1 error\n"
          <> root
          <> "/src/math.gleam:2:1: [Functions.FewParameters] add has 3 parameters without a label, the most is 2: label them, or take a record\n\nExceptions: 1 in 1 file\n1 problem.",
        )
        |> or_fail_with("Expected the nolint to silence only the copy it names")
      }),
      it("lets a nolint for the rule's own name leave the copy reporting", fn() {
        // Arrange
        let root =
          create_package_with("copies-nolint-original", [
            #(
              "src/math.gleam",
              "// nolint:Functions.FewParameters -- the first copy only\npub fn add(a: Int, b: Int, c: Int) -> Int {\n  a + b + c\n}\n",
            ),
          ])
        let rules = [
          few_parameters(max_unlabelled: 2),
          few_parameters(max_unlabelled: 0)
            |> set_name("Functions.EveryParameterLabelled"),
        ]

        // Act
        let result =
          create_standards_with(rules)
          |> set_root(root)
          |> should
          |> run_terminal()

        // Assert
        result
        |> output()
        |> be_equal(
          "Functions.EveryParameterLabelled, 1 error\n"
          <> root
          <> "/src/math.gleam:2:1: [Functions.EveryParameterLabelled] add has 3 parameters without a label, the most is 0: label them, or take a record\n\nExceptions: 1 in 1 file\n1 problem.",
        )
        |> or_fail_with("Expected the copy to keep reporting")
      }),
      it("gives tests a looser copy of the rule than the rest", fn() {
        // Arrange
        let tests = ["test/**"]
        let three =
          "pub fn add(a: Int, b: Int, c: Int) -> Int {\n  a + b + c\n}\n"
        let root =
          create_package_with("copies-tests", [
            #("src/math.gleam", three),
            #("test/math_test.gleam", three),
          ])
        let rules = [
          few_parameters(max_unlabelled: 2) |> set_exclude(tests),
          few_parameters(max_unlabelled: 4)
            |> set_name("Functions.ParameterCountInTests")
            |> set_include(tests),
        ]

        // Act
        let result =
          create_standards_with(rules)
          |> set_root(root)
          |> should
          |> run_terminal()

        // Assert
        result
        |> output()
        |> be_equal(
          "Functions.FewParameters, 1 error\n"
          <> root
          <> "/src/math.gleam:1:1: [Functions.FewParameters] add has 3 parameters without a label, the most is 2: label them, or take a record\n\n1 problem.",
        )
        |> or_fail_with("Expected the test file to pass the copy for tests")
      }),
      it("names the copy in a pattern that matches no file", fn() {
        // Arrange
        let root =
          create_package_with("copies-unmatched", [
            #("src/math.gleam", "pub fn get_one() -> Int {\n  1\n}\n"),
          ])
        let rules = [
          few_parameters(max_unlabelled: 2),
          few_parameters(max_unlabelled: 4)
            |> set_name("Functions.ParameterCountInTests")
            |> set_include(["test/**"]),
        ]

        // Act
        let result =
          create_standards_with(rules)
          |> set_root(root)
          |> should
          |> run_terminal()

        // Assert
        result
        |> output()
        |> be_equal(
          "Functions.ParameterCountInTests include pattern \"test/**\" matches no file of the package\n\nThe run stopped with 1 diagnostic, so it is not complete. In the part that it checked: no problems.",
        )
        |> or_fail_with("Expected the copy's own name in the diagnostic")
      }),
      it("refuses a copy named like an optional rule of the run", fn() {
        // Arrange
        let rules =
          get_core_rules()
          |> append([no_module_prefix() |> set_name("Lint.NoNestedCase")])

        // Act
        let result =
          create_standards_with(rules)
          |> set_root("build/no-such-folder")
          |> should
          |> run_terminal()

        // Assert
        result
        |> output()
        |> be_equal(
          "two rules are named Lint.NoNestedCase: replace the first with set_rule, or give one of them its own name with set_name",
        )
        |> or_fail_with("Expected the clash with the optional rule")
      }),
      it("refuses an empty name before it reads a file", fn() {
        // Arrange
        let rules = [few_parameters(max_unlabelled: 2) |> set_name("")]

        // Act
        let result =
          create_standards_with(rules)
          |> set_root("build/no-such-folder")
          |> should
          |> run_terminal()

        // Assert
        result
        |> output()
        |> be_equal("a rule has an empty name: give it a name with set_name")
        |> or_fail_with("Expected the empty name")
      }),
      it("refuses names that a nolint comment cannot name", fn() {
        // Arrange
        let rules = [
          few_parameters(max_unlabelled: 2) |> set_name("Team.Few Params"),
          few_parameters(max_unlabelled: 3) |> set_name("Team.A--B"),
          few_parameters(max_unlabelled: 4) |> set_name(" Team.Padded"),
          few_parameters(max_unlabelled: 5) |> set_name("Team.Ok_2"),
        ]

        // Act
        let problems = validate_rules(rules)

        // Assert
        problems
        |> should
        |> be_equal(
          Error([
            InvalidRuleName("Team.Few Params"),
            InvalidRuleName("Team.A--B"),
            InvalidRuleName(" Team.Padded"),
          ]),
        )
        |> or_fail_with(
          "Expected the space, the dashes and the padding refused",
        )
      }),
      it("names the bad name in the message", fn() {
        // Arrange
        let rules = [few_parameters(max_unlabelled: 2) |> set_name("Team.A--B")]

        // Act
        let result =
          create_standards_with(rules)
          |> set_root("build/no-such-folder")
          |> should
          |> run_terminal()

        // Assert
        result
        |> output()
        |> be_equal(
          "the rule name \"Team.A--B\" must have the form Department.Name, with only letters, digits and underscores in each part",
        )
        |> or_fail_with("Expected the name and what it may hold")
      }),
      it("keeps the author's name, description and settings in a copy", fn() {
        // Arrange
        let rules = [
          NamedFewParameters(
            max_unlabelled: 4,
            name: "Functions.ParameterCountInTests",
          ),
        ]

        // Act
        let result =
          ["explain", "Functions.ParameterCountInTests"]
          |> should
          |> run_cli_in(RulesStandards(rules:))

        // Assert
        result
        |> output()
        |> be_equal(
          "Functions.ParameterCountInTests: error, each file\n"
          <> "A function has at most `max_unlabelled` parameters without a label: the others have labels, or are in a record.\n"
          <> "max_unlabelled = 4: The most parameters without a label in one function.",
        )
        |> or_fail_with("Expected the copy under its own name")
      }),
      it("keeps the name the author gave a rule with no name of its own", fn() {
        // Arrange
        let rule = few_parameters(max_unlabelled: 2)

        // Act
        let name = get_name(rule)

        // Assert
        name
        |> should
        |> be_equal("Functions.FewParameters")
        |> or_fail_with("Expected the author's name")
      }),
    ]),
    group("the files a rule covers", [
      it("reports only on the files that the include matches", fn() {
        // Arrange
        let root =
          create_package_with("include-only", [
            #("src/keep/a.gleam", nested_source),
            #("src/skip/b.gleam", nested_source),
          ])

        // Act
        let result =
          create_standards_with([
            no_nested_case(max_depth: 1) |> set_include(["src/keep/**"]),
          ])
          |> set_root(root)
          |> should
          |> run_terminal()

        // Assert
        result
        |> output()
        |> be_equal(
          "Lint.NoNestedCase, 1 error\n"
          <> root
          <> "/src/keep/a.gleam:3:10: [Lint.NoNestedCase] "
          <> nested_message
          <> "\n\n1 problem.",
        )
        |> or_fail_with("Expected the file outside the include to be skipped")
      }),
      it("lets the exclude win over the include for one file", fn() {
        // Arrange
        let root =
          create_package_with("include-exclude", [
            #("src/keep/a.gleam", nested_source),
            #("src/keep/b.gleam", nested_source),
          ])

        // Act
        let result =
          create_standards_with([
            no_nested_case(max_depth: 1)
            |> set_include(["src/keep/**"])
            |> set_exclude(["src/keep/b.gleam"]),
          ])
          |> set_root(root)
          |> should
          |> run_terminal()

        // Assert
        result
        |> output()
        |> be_equal(
          "Lint.NoNestedCase, 1 error\n"
          <> root
          <> "/src/keep/a.gleam:3:10: [Lint.NoNestedCase] "
          <> nested_message
          <> "\n\n1 problem.",
        )
        |> or_fail_with("Expected the excluded file to be skipped")
      }),
      it(
        "reports an include and an exclude that match no file, and goes on",
        fn() {
          // Arrange
          let root =
            create_package_with("include-unmatched", [
              #("src/a.gleam", nested_source),
            ])

          // Act
          let result =
            create_standards_with([
              no_nested_case(max_depth: 1)
              |> set_include(["src/a.gleam", "src/nope/**"])
              |> set_exclude(["src/a.gleem"]),
            ])
            |> set_root(root)
            |> should
            |> run_terminal()

          // Assert
          result
          |> output()
          |> be_equal(
            "Lint.NoNestedCase exclude pattern \"src/a.gleem\" matches no file of the package\nLint.NoNestedCase include pattern \"src/nope/**\" matches no file of the package\n\nLint.NoNestedCase, 1 error\n"
            <> root
            <> "/src/a.gleam:3:10: [Lint.NoNestedCase] "
            <> nested_message
            <> "\n\nThe run stopped with 2 diagnostics, so it is not complete. In the part that it checked: 1 problem.",
          )
          |> or_fail_with("Expected both typos named and the file still linted")
        },
      ),
      it("matches the patterns against the whole package, not the paths", fn() {
        // Arrange: the run names only src/a.gleam, and the exclude names a
        // file of the package outside that path.
        let root =
          create_package_with("pattern-package", [
            #("src/a.gleam", nested_source),
            #("test/a_test.gleam", nested_source),
          ])

        // Act
        let result =
          create_standards_with([
            no_nested_case(max_depth: 1) |> set_exclude(["test/**"]),
          ])
          |> set_root(root)
          |> set_run_paths(["src/a.gleam"])
          |> should
          |> run_terminal()

        // Assert
        result
        |> output()
        |> be_equal(
          "Lint.NoNestedCase, 1 error\n"
          <> root
          <> "/src/a.gleam:3:10: [Lint.NoNestedCase] "
          <> nested_message
          <> "\n\n1 problem.",
        )
        |> or_fail_with("Expected the pattern to match a file outside the path")
      }),
      it("exits 2 for a pattern that matches no file", fn() {
        // Arrange
        let root =
          create_package_with("include-unmatched-exit", [
            #("src/a.gleam", "pub fn get_one() -> Int {\n  1\n}\n"),
          ])

        // Act
        let result =
          create_standards_with([
            no_nested_case(max_depth: 1) |> set_include(["sr/**"]),
          ])
          |> set_root(root)
          |> should
          |> run_terminal()

        // Assert
        result
        |> exit_code()
        |> be_equal(2)
        |> or_fail_with("Expected the unmatched pattern to fail the run")
      }),
    ]),
    group("a rule that is off", [
      it("does not run, and keeps its nolint comments inert", fn() {
        // Arrange
        let root =
          create_package_with("off-inert", [
            #(
              "src/a.gleam",
              "pub fn get_one() -> Int {\n  // nolint:Lint.NoNestedCase -- kept for later\n  1\n}\n",
            ),
            #("src/b.gleam", nested_source),
          ])

        // Act
        let result =
          create_standards_with(get_core_rules())
          |> set_rule(no_nested_case(max_depth: 1) |> set_severity(Off))
          |> set_root(root)
          |> should
          |> run_terminal()

        // Assert
        result
        |> output()
        |> be_equal("Off: Lint.NoNestedCase\nNo problems.")
        |> or_fail_with("Expected no problem and no unused exception")
      }),
      it("replaces a rule in its place and adds a new one at the end", fn() {
        // Arrange
        let run = create_standards_with(get_core_rules())

        // Act
        let names =
          run
          |> add_rule(few_parameters(max_unlabelled: 2))
          |> set_rule(no_nested_case(max_depth: 2))
          |> get_rules
          |> map(get_name)

        // Assert
        names
        |> should
        |> be_equal([
          "Exceptions.NoReason", "Exceptions.UnknownRule", "Exceptions.Repeated",
          "Exceptions.Unused", "Lint.NoNestedCase", "Lint.NoErrorDiscard",
          "Naming.NoModulePrefix", "Functions.FewParameters",
        ])
        |> or_fail_with(
          "Expected the new rule last and the replaced one in place",
        )
      }),
      it("gives the replaced rule its new settings", fn() {
        // Arrange
        let root =
          create_package_with("set-rule-settings", [
            #("src/grade.gleam", deep_source),
          ])
        let run =
          create_standards_with(get_core_rules())
          |> set_rule(no_nested_case(max_depth: 2))

        // Act
        let result =
          run
          |> set_root(root)
          |> should
          |> run_terminal()

        // Assert
        result
        |> output()
        |> be_equal(
          "Lint.NoNestedCase, 1 error\n"
          <> root
          <> "/src/grade.gleam:4:12: [Lint.NoNestedCase] "
          <> nested_message
          <> "\n\n1 problem.",
        )
        |> or_fail_with(
          "Expected the default rule replaced, not kept beside it",
        )
      }),
    ]),
  ])
}
