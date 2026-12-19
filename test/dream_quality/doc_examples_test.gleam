//// The examples in the doc comments of src are copies of the files in
//// test/snippets/doc. These tests run those files, so an example that
//// stops working fails here.

import dream_quality.{
  AllFiles, CheckedFile, DuplicateRule, EachFile, InputNotAllowed, NoRuleToSet,
  UncheckedFile, ValueChange, format_setting_value, get_name, get_setting_values,
  get_severity, run_rules_on_file, set_input, set_texts, validate_rules,
}
import dream_quality/reporter
import dream_quality/result.{create_run_result, get_rule_facts} as _
import dream_quality/rules/code.{no_error_discard, no_nested_case}
import dream_quality/rules/docs.{readme_section_order}
import dream_quality/rules/git.{create_forbidden_paths, forbidden_files_ignored}
import dream_quality/rules/modules.{Imports, Types, order_in_file}
import dream_quality/rules/names.{no_module_prefix}
import dream_quality/sample.{get_problems, run_rule, validate_problems}
import dream_quality/severity.{Off, Warn}
import dream_quality/standards
import dream_test/matchers.{be_equal, be_error, be_ok, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, group, it}
import fixtures/commands.{CountedStandards, run_in_vm}
import fixtures/projects.{create_package_with}
import fixtures/rule_names.{
  get_outcome_rule_names, get_package_rule_names, get_rule_names,
  get_rules_default,
}
import fixtures/valid_rules.{create_valid_rules}
import gleam/list.{flat_map, length, map, repeat, take}
import gleam/result
import matchers/have_problems.{have_problems}
import snippets/doc/allowed_words_rule.{
  banned_words, words_setting as banned_words_setting,
}
import snippets/doc/check_requests.{get_check_requests}
import snippets/doc/check_rules.{check_twin_rules}
import snippets/doc/check_standards.{check_missing_rule}
import snippets/doc/checked_rules.{get_checked_names, get_rules_without_nesting}
import snippets/doc/count_reporter.{count_reporter}
import snippets/doc/create_rule.{no_todo}
import snippets/doc/describe_changes.{create_changed_run, describe_changes}
import snippets/doc/describe_rule.{describe_rule}
import snippets/doc/describe_run.{create_stopped_run, describe_run}
import snippets/doc/dream_error.{describe_missing_file}
import snippets/doc/explained_rule.{no_nested_case_of_the_team}
import snippets/doc/few_modules.{few_modules}
import snippets/doc/licence_rule.{get_licence_paths, licence_named}
import snippets/doc/lint_copy.{get_problem_paths}
import snippets/doc/lint_package.{lint_with_unchecked}
import snippets/doc/lint_sources.{lint_unsaved}
import snippets/doc/list_settings.{list_settings}
import snippets/doc/markdown_fences.{get_example_lines}
import snippets/doc/markdown_links.{get_example_targets}
import snippets/doc/max_lines.{max_lines}
import snippets/doc/necessary_file.{is_necessary_files_text_check}
import snippets/doc/no_dev_modules.{no_dev_modules}
import snippets/doc/no_space_in_path.{no_space_in_path}
import snippets/doc/ordered_setting.{describe_setting, levels_setting}
import snippets/doc/package_folder.{create_shop_run, get_repository_path}
import snippets/doc/package_rule_changes.{get_changes_of_the_team}
import snippets/doc/package_rule_names.{describe_package}
import snippets/doc/pick_rules.{get_rules}
import snippets/doc/positions.{get_positions}
import snippets/doc/public_api_size.{public_api_size}
import snippets/doc/repository_files.{
  get_added_commits, get_log_messages, get_no_logs_ignore_paths,
  is_no_logs_repository_check,
}
import snippets/doc/rule_copy.{get_parameter_rules}
import snippets/doc/rule_facts.{create_saved_facts, describe_facts}
import snippets/doc/rule_run_settings.{get_rule_run_settings}
import snippets/doc/sample_assert.{reports_a_name_that_repeats_the_module_test}
import snippets/doc/sample_missing_file.{validate_missing_files}
import snippets/doc/sample_one_file.{create_cart_sample}
import snippets/doc/sample_problems.{show_nested_case}
import snippets/doc/sample_run.{validate_cart_total}
import snippets/doc/sample_two_files.{
  create_cart_and_test_sample, expect_source_problem,
}
import snippets/doc/sample_types.{
  create_cart_api_sample, create_untyped_total_sample, expect_cart_api_problems,
  expect_untyped_total_problem,
}
import snippets/doc/standards_root.{get_checked_folder}
import snippets/doc/standards_settings.{get_standards_settings}
import snippets/doc/start_numbers.{create_compared_run, describe_comparison}
import snippets/doc/strict_rule.{can_have_exceptions, get_strict_discard_rule}
import snippets/doc/strict_standards.{get_strict_standards}
import snippets/doc/team_reporter.{
  get_counted_standards, get_team_reporter_names,
}
import snippets/doc/team_with_package.{get_package_names, get_team_standards}
import snippets/doc/try_reporter.{try_count_reporter}
import snippets/doc/typed_rule.{
  is_float_total_types_check, no_float_total_result,
}

const nested_source =
  "pub fn grade(score: Int) -> String {
  case score {
    1 -> case score {
      _ -> \"low\"
    }
    _ -> \"high\"
  }
}
"

const clean_source =
  "pub fn grade(score: Int) -> Int {
  score
}
"

pub fn tests() -> TestSuite {
  describe("the doc comment examples", [
    group("rules of your own", [
      it("reports a module that holds a TODO", fn() {
        // Arrange
        let root =
          create_package_with("doc-todo", [
            #("src/app.gleam", "// TODO: name it\n" <> clean_source),
          ])

        // Act
        let result = get_rule_names(root <> "/src/app.gleam", [no_todo()])

        // Assert
        result
        |> should
        |> be_equal(["Team.NoTodo"])
        |> or_fail_with("Expected the TODO to be reported")
      }),
      it("reports nothing in a module without a TODO", fn() {
        // Arrange
        let root =
          create_package_with("doc-no-todo", [#("src/app.gleam", clean_source)])

        // Act
        let result = get_rule_names(root <> "/src/app.gleam", [no_todo()])

        // Assert
        result
        |> should
        |> be_equal([])
        |> or_fail_with("Expected no problem")
      }),
      it("reports a module with more lines than the setting allows", fn() {
        // Arrange
        let root =
          create_package_with("doc-max-lines", [
            #("src/app.gleam", clean_source),
          ])

        // Act
        let result =
          get_rule_names(root <> "/src/app.gleam", [max_lines(most: 3)])

        // Assert
        result
        |> should
        |> be_equal(["Team.MaxLines"])
        |> or_fail_with("Expected 4 lines to be more than 3")
      }),
      it("reports nothing at exactly the number of lines allowed", fn() {
        // Arrange
        let root =
          create_package_with("doc-max-lines-edge", [
            #("src/app.gleam", clean_source),
          ])

        // Act
        let result =
          get_rule_names(root <> "/src/app.gleam", [max_lines(most: 4)])

        // Assert
        result
        |> should
        |> be_equal([])
        |> or_fail_with("Expected 4 lines to be allowed")
      }),
      it("lists the setting that the rule set", fn() {
        // Arrange
        let rule = max_lines(most: 200)

        // Act
        let result = list_settings(rule)

        // Assert
        result
        |> should
        |> be_equal(["most = 200: The most lines in one module."])
        |> or_fail_with("Expected the setting with its value")
      }),
      it("reports a module under dev and not one under src", fn() {
        // Arrange
        let root =
          create_package_with("doc-dev", [
            #("src/app.gleam", clean_source),
            #("dev/tool.gleam", clean_source),
          ])

        // Act
        let result =
          get_package_rule_names(
            [
              CheckedFile(root <> "/src/app.gleam", "src/app.gleam", []),
              CheckedFile(root <> "/dev/tool.gleam", "dev/tool.gleam", []),
            ],
            [no_dev_modules()],
          )

        // Assert
        result
        |> should
        |> be_equal([[], ["Team.NoDevModules"]])
        |> or_fail_with("Expected only the dev module to be reported")
      }),
      it("reports the file whose path holds a space", fn() {
        // Arrange
        let root =
          create_package_with("doc-space", [
            #("src/app.gleam", clean_source),
            #("src/my app.gleam", clean_source),
          ])

        // Act
        let result =
          get_package_rule_names(
            [
              CheckedFile(root <> "/src/app.gleam", "src/app.gleam", []),
              CheckedFile(root <> "/src/my app.gleam", "src/my app.gleam", []),
            ],
            [no_space_in_path()],
          )

        // Assert
        result
        |> should
        |> be_equal([[], ["Team.NoSpaceInPath"]])
        |> or_fail_with("Expected only the path with a space")
      }),
      it("reports a package with 51 modules on its first file", fn() {
        // Arrange
        let root =
          create_package_with("doc-many", [#("src/app.gleam", clean_source)])
        let path = root <> "/src/app.gleam"
        let files = [
          CheckedFile(path, "src/app.gleam", []),
          ..repeat(UncheckedFile(path, "src/other.gleam"), 50)
        ]

        // Act
        let result = get_package_rule_names(files, [few_modules()]) |> take(1)

        // Assert
        result
        |> should
        |> be_equal([["Team.FewModules"]])
        |> or_fail_with("Expected 51 modules to be too many")
      }),
      it("reports nothing in a package with 50 modules", fn() {
        // Arrange
        let root =
          create_package_with("doc-fifty", [#("src/app.gleam", clean_source)])
        let path = root <> "/src/app.gleam"
        let files = [
          CheckedFile(path, "src/app.gleam", []),
          ..repeat(UncheckedFile(path, "src/other.gleam"), 49)
        ]

        // Act
        let result = get_package_rule_names(files, [few_modules()]) |> take(1)

        // Assert
        result
        |> should
        |> be_equal([[]])
        |> or_fail_with("Expected 50 modules to be allowed")
      }),
      it("lets the module count rule run only over all files", fn() {
        // Arrange
        let rule = few_modules() |> set_input(EachFile)

        // Act
        let result = validate_rules([rule])

        // Assert
        result
        |> should
        |> be_error()
        |> be_equal([InputNotAllowed("Team.FewModules", EachFile)])
        |> or_fail_with("Expected EachFile to be refused")
      }),
    ]),
    group("reading a rule", [
      it("describes a rule with its why and its link", fn() {
        // Arrange
        let rule = no_nested_case_of_the_team()

        // Act
        let result = describe_rule(rule)

        // Assert
        result
        |> should
        |> be_equal(
          "Lint.NoNestedCase: Cases are nested at most `max_depth` levels deep. A named function says what the inner choice is about. See https://example.com/standards#nested-case",
        )
        |> or_fail_with("Expected the why and the link after the description")
      }),
      it("describes a rule with no why and no link by its description", fn() {
        // Arrange
        let rule = no_todo()

        // Act
        let result = describe_rule(rule)

        // Assert
        result
        |> should
        |> be_equal("Team.NoTodo: A module holds no TODO. ")
        |> or_fail_with("Expected no text for the missing why and link")
      }),
      it("reads back the copy for the tests as a warning on the tests", fn() {
        // Arrange
        let rules = get_parameter_rules()

        // Act
        let result = map(rules, get_rule_run_settings)

        // Assert
        result
        |> should
        |> be_equal([
          #(severity.Error, EachFile, [], ["test/**"]),
          #(Warn, EachFile, ["test/**"], []),
        ])
        |> or_fail_with("Expected each copy with its own files")
      }),
      it("allows exceptions for a rule until a team forbids them", fn() {
        // Arrange
        let rule = no_error_discard()

        // Act
        let allowed = can_have_exceptions(rule)

        // Assert
        allowed
        |> should
        |> be_equal(True)
        |> or_fail_with("Expected a rule to allow exceptions")
      }),
      it("allows no exception for the strict rule of the example", fn() {
        // Arrange
        let rule = get_strict_discard_rule()

        // Act
        let allowed = can_have_exceptions(rule)

        // Assert
        allowed
        |> should
        |> be_equal(False)
        |> or_fail_with("Expected the strict rule to allow no exception")
      }),
      it("gives each copy of the parameter rule its own name", fn() {
        // Arrange
        let rules = get_parameter_rules()

        // Act
        let result = map(rules, get_name)

        // Assert
        result
        |> should
        |> be_equal([
          "Functions.FewParameters",
          "Functions.FewParametersInTests",
        ])
        |> or_fail_with("Expected two names")
      }),
      it("reads the input that the dev module rule set", fn() {
        // Arrange
        let rule = no_dev_modules()

        // Act
        let result = get_rule_run_settings(rule)

        // Assert
        result
        |> should
        |> be_equal(#(severity.Error, AllFiles, [], []))
        |> or_fail_with("Expected AllFiles at error severity")
      }),
      it("lists the optional rules in the order given", fn() {
        // Arrange
        let rules = get_rules()

        // Act
        let result = map(rules, get_name)

        // Assert
        result
        |> should
        |> be_equal([
          "Lint.NoNestedCase",
          "Lint.NoErrorDiscard",
          "Naming.NoModulePrefix",
          "Functions.FewParameters",
        ])
        |> or_fail_with("Expected the four rules")
      }),
      it("lets a case inside a case pass with max_depth 2", fn() {
        // Arrange
        let root =
          create_package_with("doc-pick", [#("src/app.gleam", nested_source)])

        // Act
        let result = get_rule_names(root <> "/src/app.gleam", get_rules())

        // Assert
        result
        |> should
        |> be_equal([])
        |> or_fail_with("Expected one level of nesting to pass")
      }),
    ]),
    group("checking rules and standards", [
      it("reports two rules with one name", fn() {
        // Act
        let result = check_twin_rules()

        // Assert
        result
        |> should
        |> be_error()
        |> be_equal([DuplicateRule("Lint.NoNestedCase")])
        |> or_fail_with("Expected the duplicate name")
      }),
      it("reports a set_rule with no rule to replace", fn() {
        // Act
        let result = check_missing_rule()

        // Assert
        result
        |> should
        |> be_error()
        |> be_equal([NoRuleToSet("Functions.FewParameters")])
        |> or_fail_with("Expected the missing rule")
      }),
      it("reads back the settings of the strict standards", fn() {
        // Arrange
        let strict = get_strict_standards()

        // Act
        let result = get_standards_settings(strict)

        // Assert
        result
        |> should
        |> be_equal(#(
          [
            "Exceptions.NoReason", "Exceptions.UnknownRule",
            "Exceptions.Repeated", "Exceptions.Unused", "Lint.NoNestedCase",
            "Lint.NoErrorDiscard", "Functions.FewParameters",
          ],
          ["src"],
          ["test/fixtures/**"],
          True,
        ))
        |> or_fail_with("Expected every setting of the run")
      }),
      it("replaces the nested case rule in its place", fn() {
        // Arrange
        let strict = get_strict_standards()

        // Act
        let result =
          standards.get_rules(strict)
          |> flat_map(get_setting_values)
          |> map(format_setting_value)

        // Assert
        result
        |> should
        |> be_equal(["2", "2"])
        |> or_fail_with("Expected max_depth 2 and max_unlabelled 2")
      }),
      it("gives the shared error message for a missing file", fn() {
        // Act
        let result = describe_missing_file()

        // Assert
        result
        |> should
        |> be_equal("could not read src/app.gleam")
        |> or_fail_with("Expected the message of the Dream error")
      }),
    ]),
    group("running the rules", [
      it("reads the names of the rules that validation checked", fn() {
        // Act
        let names = get_checked_names()

        // Assert
        names
        |> should
        |> be_ok
        |> be_equal(["Functions.FewParameters", "Lint.NoNestedCase"])
        |> or_fail_with("Expected the two rules, in their order")
      }),
      it("turns off the rule of nested cases and keeps the other on", fn() {
        // Act
        let severities =
          get_rules_without_nesting() |> result.map(map(_, get_severity))

        // Assert
        severities
        |> should
        |> be_ok
        |> be_equal([severity.Error, Off])
        |> or_fail_with("Expected the rule of nested cases to be off")
      }),
      it("reports the problems of a copy at the path of the original", fn() {
        // Arrange
        let root =
          create_package_with("doc-copy", [#("tmp/copy.gleam", nested_source)])

        // Act
        let result =
          get_problem_paths(
            root <> "/tmp/copy.gleam",
            "src/grade.gleam",
            rules: create_valid_rules([no_nested_case(max_depth: 1)]),
          )

        // Assert
        result
        |> should
        |> be_ok()
        |> be_equal(["src/grade.gleam"])
        |> or_fail_with("Expected the path of the original")
      }),
      it("gives the line and the column of the inner case", fn() {
        // Arrange
        let root =
          create_package_with("doc-positions", [
            #("src/grade.gleam", nested_source),
          ])

        // Act
        let result =
          run_rules_on_file(
            root <> "/src/grade.gleam",
            create_valid_rules(get_rules_default()),
          )
          |> result.map(get_positions)

        // Assert
        result
        |> should
        |> be_ok()
        |> be_equal([#(3, 10)])
        |> or_fail_with("Expected line 3, column 10")
      }),
      it("reports the checked file and nothing in the unchecked file", fn() {
        // Arrange
        let root =
          create_package_with("doc-unchecked", [
            #("src/a.gleam", nested_source),
            #("src/b.gleam", nested_source),
          ])

        // Act
        let result =
          lint_with_unchecked(root <> "/src/a.gleam", root <> "/src/b.gleam")
          |> result.map(map(_, get_outcome_rule_names))

        // Assert
        result
        |> should
        |> be_ok
        |> be_equal([["Lint.NoNestedCase"], []])
        |> or_fail_with("Expected a problem only in the checked file")
      }),
    ]),
    group("reporting a run", [
      it("gives the name and the count of the reporter of the example", fn() {
        // Act
        let result = try_count_reporter()

        // Assert
        result
        |> should
        |> be_equal(#("count", "1"))
        |> or_fail_with("Expected the name and one problem")
      }),
      it(
        "describes the facts that a saved run gives back, with every reader",
        fn() {
          // Arrange
          let facts = create_saved_facts()

          // Act
          let result = describe_facts(facts)

          // Assert
          result
          |> should
          |> be_equal(
            "Team.ShortNames; Names have at most 20 letters.; texts README.md; warn; A short name fits on one line.; https://example.com/short-names; include src/**; exclude src/generated/**; Name the thing, not its type.; 1 part guidances; 1 settings",
          )
          |> or_fail_with("Expected each fact of the saved rule")
        },
      ),
      it("gets the paths that a rule of the repository asks Git about", fn() {
        // Arrange
        let rule =
          forbidden_files_ignored(
            create_forbidden_paths(patterns: ["**/*.key"]),
          )

        // Act
        let result = describe_facts(get_rule_facts(rule))

        // Assert
        result
        |> should
        |> be_equal(
          "Git.ForbiddenFilesIgnored; Git ignores secret files.; the files of Git, asks x.key x/x.key; error; no reason; no link; include ; exclude ; no guidance; 0 part guidances; 3 settings",
        )
        |> or_fail_with("Expected the facts of Git.ForbiddenFilesIgnored")
      }),
      it("gets the facts of a rule of the standards", fn() {
        // Arrange
        let rule = no_nested_case(max_depth: 1)

        // Act
        let result = describe_facts(get_rule_facts(rule))

        // Assert
        result
        |> should
        |> be_equal(
          "Lint.NoNestedCase; Cases are nested at most `max_depth` levels deep.; each module; error; no reason; no link; include ; exclude ; no guidance; 0 part guidances; 1 settings",
        )
        |> or_fail_with("Expected the facts of Lint.NoNestedCase")
      }),
      it("describes the stopped run of the example with every reader", fn() {
        // Arrange
        let run = create_stopped_run()

        // Act
        let result = describe_run(run)

        // Assert
        result
        |> should
        |> be_equal(
          "ran Lint.NoNestedCase on 4 files; off Lint.NoErrorDiscard; not run Functions.FewParameters; 1 notes; 0 problems; 1 diagnostics; 1 exceptions; exceptions listed yes; quiet no; timed yes; settings listed yes; warn fails yes; checked yes; exit code 2",
        )
        |> or_fail_with("Expected the description of the stopped run")
      }),
      it("gives one completed request for a run with no problem", fn() {
        // Arrange
        let run = create_run_result(rules: [], problems: [], diagnostics: [])

        // Act
        let requests = get_check_requests(run)

        // Assert
        requests
        |> should
        |> be_equal(
          "[{\"name\":\"Standards\",\"status\":\"completed\",\"conclusion\":\"success\",\"output\":{\"title\":\"No problems\",\"summary\":\"**No problems**\",\"annotations\":[]}}]",
        )
        |> or_fail_with("Expected one completed request")
      }),
      it("describes the numbers of a branch", fn() {
        // Arrange
        let run = create_compared_run()

        // Act
        let description = describe_comparison(run)

        // Assert
        description
        |> should
        |> be_equal("numbers shown, 1 rule compared")
        |> or_fail_with("Expected the numbers of one rule")
      }),
      it("gives a path from the root of the repository", fn() {
        // Arrange
        let run = create_shop_run()

        // Act
        let path = get_repository_path(run, "src/cart.gleam")

        // Assert
        path
        |> should
        |> be_equal("shop/src/cart.gleam")
        |> or_fail_with("Expected the path with the folder of the package")
      }),
      it("lists the reporter that the example standards add", fn() {
        // Arrange
        let standards = get_counted_standards()

        // Act
        let result = get_team_reporter_names(standards)

        // Assert
        result
        |> should
        |> be_equal(["count"])
        |> or_fail_with("Expected the count reporter")
      }),
      it("prints the count when the command line chooses the reporter", fn() {
        // Arrange
        let root =
          create_package_with("doc-count-reporter", [
            #("src/grade.gleam", nested_source),
          ])
        let standards = CountedStandards

        // Act
        let outcome =
          run_in_vm(arguments: ["--reporter=count", root], standards:)

        // Assert
        outcome.output
        |> should
        |> be_equal("1")
        |> or_fail_with("Expected one problem from the count reporter")
      }),
      it("names the reporter of the example count", fn() {
        // Arrange
        let count = count_reporter()

        // Act
        let result = reporter.get_name(count)

        // Assert
        result
        |> should
        |> be_equal("count")
        |> or_fail_with("Expected the name count")
      }),
    ]),
    group("testing a rule", [
      it("lints code that is not saved", fn() {
        // Arrange
        let text =
          "pub fn get_total(a, b) {\n  case a {\n    _ -> case b { _ -> 1 }\n  }\n}\n"

        // Act
        let names =
          lint_unsaved(text) |> result.map(flat_map(_, get_outcome_rule_names))

        // Assert
        names
        |> should
        |> be_ok
        |> be_equal(["Lint.NoNestedCase"])
        |> or_fail_with("Expected the nested case of the text")
      }),
      it("passes the example of a sample with its problem", fn() {
        // Arrange
        let check = validate_cart_total

        // Act
        let outcome = check()

        // Assert
        outcome
        |> should
        |> be_equal(Ok(Nil))
        |> or_fail_with("Expected the example to pass")
      }),
      it("passes the expected problem of one of two files", fn() {
        // Arrange
        let sample = create_cart_and_test_sample()

        // Act
        let outcome =
          sample
          |> run_rule(no_module_prefix())
          |> validate_problems([expect_source_problem()])

        // Assert
        outcome
        |> should
        |> be_equal(Ok(Nil))
        |> or_fail_with("Expected the problem of the source module only")
      }),
      it("passes the problem of a rule that reads types", fn() {
        // Arrange
        let sample = create_untyped_total_sample()

        // Act
        let outcome =
          sample
          |> run_rule(no_float_total_result())
          |> validate_problems([expect_untyped_total_problem()])

        // Assert
        outcome
        |> should
        |> be_equal(Ok(Nil))
        |> or_fail_with("Expected the problem of the typed total")
      }),
      it("tells the size of each public module, and not of a hidden one", fn() {
        // Arrange
        let sample = create_cart_api_sample()

        // Act
        let outcome =
          sample
          |> run_rule(public_api_size())
          |> validate_problems(expect_cart_api_problems())

        // Assert
        outcome
        |> should
        |> be_equal(Ok(Nil))
        |> or_fail_with("Expected the size of shop/cart and shop/price")
      }),
      it(
        "names an ordered setting with its order, and a plain one or a number without",
        fn() {
          // Arrange
          let rule =
            no_nested_case(max_depth: 1)
            |> set_texts(levels_setting(), ["a", "b"])
            |> set_texts(banned_words_setting(), ["ctx"])

          // Act
          let names = map(get_setting_values(rule), describe_setting)

          // Assert
          names
          |> should
          |> be_equal(["max_depth", "levels, in order", "words"])
          |> or_fail_with("Expected only the levels to be in order")
        },
      ),
      it("names the order of the parts of a file and of the sections", fn() {
        // Arrange
        let rules = [
          order_in_file(order: [Imports, Types]),
          readme_section_order(["Install", "Use"]),
        ]

        // Act
        let names = flat_map(rules, get_setting_values) |> map(describe_setting)

        // Assert
        names
        |> should
        |> be_equal(["order, in order", "sections, in order"])
        |> or_fail_with("Expected both settings to be in order")
      }),
      it("says that a rule reads types", fn() {
        // Act
        let is_types = is_float_total_types_check()

        // Assert
        is_types
        |> should
        |> be_equal(True)
        |> or_fail_with("Expected a rule with OnTypes to read types")
      }),
      it("shows the problems of a run", fn() {
        // Arrange
        let show = show_nested_case

        // Act
        let text = show()

        // Assert
        text
        |> should
        |> be_equal(Ok(
          "src/shop/cart.gleam:3:10  case b { _ -> 1 }\n    case nested inside case, factor it into a helper",
        ))
        |> or_fail_with("Expected the place, the code and the message")
      }),
      it("passes the example with plain assert", fn() {
        // Arrange
        let test_function = reports_a_name_that_repeats_the_module_test

        // Act
        let outcome = test_function()

        // Assert
        outcome
        |> should
        |> be_equal(Nil)
        |> or_fail_with("Expected the assert to hold")
      }),
      it("makes a sample of one file", fn() {
        // Arrange
        let sample = create_cart_sample()

        // Act
        let outcome =
          sample
          |> run_rule(no_module_prefix())
          |> result.map(get_problems)
          |> result.map(length)

        // Assert
        outcome
        |> should
        |> be_equal(Ok(1))
        |> or_fail_with("Expected the one problem of the sample")
      }),
    ]),
    group("rule packages and texts", [
      it("reports a LICENCE that does not name the licence", fn() {
        // Arrange
        let sample =
          sample.create_sample(path: "LICENCE", source: "MIT License\n")

        // Act
        let problems = run_rule(sample, licence_named())

        // Assert
        problems
        |> should
        |> have_problems([
          sample.create_expected_problem(
            at: "MIT License",
            message: "LICENCE does not start with Apache License",
          ),
        ])
        |> or_fail_with("Expected the first line")
      }),
      it("passes a LICENCE that names the licence", fn() {
        // Arrange
        let sample =
          sample.create_sample(path: "LICENCE", source: "Apache License\n")

        // Act
        let problems = run_rule(sample, licence_named())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected no problem")
      }),
      it("gives the paths that the licence rule reads", fn() {
        // Arrange
        let expected = ["LICENCE"]

        // Act
        let paths = get_licence_paths()

        // Assert
        paths
        |> should
        |> be_equal(expected)
        |> or_fail_with("Expected LICENCE")
      }),
      it("reads the targets of the links of a line", fn() {
        // Arrange
        let expected = ["logo.png", "docs/guides/start.md", "#install"]

        // Act
        let targets = get_example_targets()

        // Assert
        targets
        |> should
        |> be_equal(expected)
        |> or_fail_with("Expected the image, the guide and the heading")
      }),
      it("finds the fence of a guide that names no language", fn() {
        // Arrange
        let expected = [7]

        // Act
        let lines = get_example_lines()

        // Assert
        lines
        |> should
        |> be_equal(expected)
        |> or_fail_with("Expected the fence on line 7")
      }),
      it(
        "reports the log file in Git and the log that Git does not ignore",
        fn() {
          // Arrange
          let expected = [
            "Git does not ignore x.log: add *.log to .gitignore",
            "debug.log is in Git: remove it",
          ]

          // Act
          let messages = get_log_messages()

          // Assert
          messages
          |> should
          |> be_ok
          |> be_equal(expected)
          |> or_fail_with("Expected the two problems of the log rule")
        },
      ),
      it("calls a check of the repository a check of the repository", fn() {
        // Arrange
        let expected = #(True, ["x.log"])

        // Act
        let read = #(is_no_logs_repository_check(), get_no_logs_ignore_paths())

        // Assert
        read
        |> should
        |> be_equal(expected)
        |> or_fail_with(
          "Expected a check of the repository that asks about x.log",
        )
      }),
      it("gives the commit that added a file of the repository", fn() {
        // Arrange
        let expected = ["1a2b3c4"]

        // Act
        let commits = get_added_commits()

        // Assert
        commits
        |> should
        |> be_equal(expected)
        |> or_fail_with("Expected the commit of debug.log")
      }),
      it("calls a check with no path a check of texts", fn() {
        // Arrange
        let expected = True

        // Act
        let is_text = is_necessary_files_text_check()

        // Assert
        is_text
        |> should
        |> be_equal(expected)
        |> or_fail_with("Expected a check of texts")
      }),
      it("passes the missing files of a sample with only a README", fn() {
        // Arrange
        let expected = Ok(Nil)

        // Act
        let checked = validate_missing_files()

        // Assert
        checked
        |> should
        |> be_equal(expected)
        |> or_fail_with("Expected the missing CHANGELOG.md and LICENSE")
      }),
      it("reports each banned word with its line", fn() {
        // Arrange
        let sample =
          sample.create_sample(
            path: "README.md",
            source: "# Shop\nIt simply works.\nObviously fine.\n",
          )

        // Act
        let problems = run_rule(sample, banned_words())

        // Assert
        problems
        |> should
        |> have_problems([
          sample.create_expected_problem(at: "It simply", message: "simply"),
        ])
        |> or_fail_with("Expected only the word of the list, in its case")
      }),
      it("names a rule package and its rules", fn() {
        // Arrange
        let expected =
          "shop_standards: Lint.NoNestedCase, Lint.NoErrorDiscard, Functions.FewParameters, Imports.DependencyLevels"

        // Act
        let text = describe_package()

        // Assert
        text
        |> should
        |> be_equal(expected)
        |> or_fail_with("Expected the name and the rules in order")
      }),
      it("finds what a team changed in a rule of a package", fn() {
        // Arrange
        let expected = [
          ValueChange(part: "severity", before: "error", after: "warn"),
        ]

        // Act
        let changes = get_changes_of_the_team()

        // Assert
        changes
        |> should
        |> be_equal(expected)
        |> or_fail_with("Expected the change of the severity")
      }),
      it("names the packages of the standards", fn() {
        // Arrange
        let expected = ["shop_standards"]

        // Act
        let names = get_package_names()

        // Assert
        names
        |> should
        |> be_equal(expected)
        |> or_fail_with("Expected the package")
      }),
      it("accepts the standards of a team that changes a package", fn() {
        // Arrange
        let team = get_team_standards()

        // Act
        let checked = standards.validate_standards(team)

        // Assert
        checked
        |> should
        |> be_ok
        |> or_fail_with("Expected the changes to be valid")
      }),
      it("gives the root of the standards", fn() {
        // Arrange
        let expected = ".."

        // Act
        let root = get_checked_folder()

        // Assert
        root
        |> should
        |> be_equal(expected)
        |> or_fail_with("Expected the root")
      }),
      it("describes the changes of a run", fn() {
        // Arrange
        let run = create_changed_run()

        // Act
        let lines = describe_changes(run)

        // Assert
        lines
        |> should
        |> be_equal(["Lint.NoNestedCase of shop_standards, 1 change"])
        |> or_fail_with("Expected one line")
      }),
    ]),
  ])
}
