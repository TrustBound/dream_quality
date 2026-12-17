//// Rule scope: a rule's check gets each file alone or all files together.
//// The tests run rules of both scopes through the library's package run and
//// through the command, and try to make a rule report in the wrong file,
//// see a part of the package, or slip past the excludes and nolint.

import dream_errors.{type Error as DreamError}
import dream_standards.{
  type FileOutcome, type LintReport, type PackageFile, type StandardsError,
  AllFiles, CheckedFile, ContextFile, EachFile, default_rules, no_nested_case,
  run_rules, run_rules_on_file, run_rules_on_package, set_exclude, set_scope,
  set_severity,
}
import dream_standards/severity
import dream_standards/standards
import dream_test/matchers.{be_equal, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, group, it}
import fixtures/expected.{nested_source}
import fixtures/outcomes.{format_outcomes}
import fixtures/packages.{create_package_with}
import fixtures/rules.{
  every_module_rule, module_names_rule, unimported_module_rule,
}
import fixtures/snapshots
import gleam/list
import gleam/result
import matchers/exit_code.{exit_code}
import matchers/output.{output}
import matchers/run_cli_with.{run_cli_with, run_cli_with_standards}
import snippets/all_files_rule.{tested_module}

const plain_source = "pub fn get_one() -> Int {\n  1\n}\n"

const broken_source = "pub fn get_one( {\n"

const untested = "no test module for this module"

const suppressed_source =
  "pub fn get_one() -> Int { 1 } // nolint:Team.TestedModule -- generated code\n"

pub fn tests() -> TestSuite {
  describe("rule scope", [
    group("the library's package run", [
      it("reports a finding in the second file, not the first", fn() {
        // Arrange
        let root =
          create_package_with("package-second", [
            #("src/a.gleam", plain_source),
            #("src/b.gleam", plain_source),
            #("test/a_test.gleam", plain_source),
          ])
        let files =
          create_checked_files(root, ["src/a.gleam", "src/b.gleam"])
          |> list.append([create_context_file(root, "test/a_test.gleam")])

        // Act
        let outcomes = run_rules_on_package(files, [tested_module()])

        // Assert
        outcomes
        |> format_outcomes()
        |> should
        |> be_equal(["src/b.gleam Team.TestedModule warn: " <> untested])
        |> or_fail_with("Expected the offense in src/b.gleam only")
      }),
      it("gives an all-files check every file, context files included", fn() {
        // Arrange
        let root =
          create_package_with("package-every", [
            #("src/a.gleam", plain_source),
            #("src/b.gleam", plain_source),
          ])
        let files = [
          create_context_file(root, "src/a.gleam"),
          create_checked_file(root, "src/b.gleam"),
        ]

        // Act
        let outcomes = run_rules_on_package(files, [every_module_rule()])

        // Assert
        outcomes
        |> format_outcomes()
        |> should
        |> be_equal([
          "src/b.gleam Test.EveryModule error: seen: src/a.gleam, src/b.gleam",
        ])
        |> or_fail_with("Expected one offense, in the checked file only")
      }),
      it("reports each finding once when every file is checked", fn() {
        // Arrange
        let root =
          create_package_with("package-once", [
            #("src/a.gleam", plain_source),
            #("src/b.gleam", plain_source),
            #("test/a_test.gleam", plain_source),
          ])
        let files =
          create_checked_files(root, [
            "src/a.gleam", "src/b.gleam", "test/a_test.gleam",
          ])

        // Act
        let outcomes = run_rules_on_package(files, [every_module_rule()])

        // Assert
        outcomes
        |> format_outcomes()
        |> should
        |> be_equal([
          "src/a.gleam Test.EveryModule error: seen: src/a.gleam, src/b.gleam, test/a_test.gleam",
          "src/b.gleam Test.EveryModule error: seen: src/a.gleam, src/b.gleam, test/a_test.gleam",
          "test/a_test.gleam Test.EveryModule error: seen: src/a.gleam, src/b.gleam, test/a_test.gleam",
        ])
        |> or_fail_with("Expected exactly one offense in each file")
      }),
      it(
        "keeps a file that skips an all-files rule in what the rule sees",
        fn() {
          // Arrange
          let root =
            create_package_with("package-skip", [
              #("src/a.gleam", plain_source),
              #("src/b.gleam", plain_source),
            ])
          let files = [
            CheckedFile(
              read_path: root <> "/src/a.gleam",
              report_path: "src/a.gleam",
              skipped_rules: [every_module_rule()],
            ),
            create_checked_file(root, "src/b.gleam"),
          ]

          // Act
          let outcomes = run_rules_on_package(files, [every_module_rule()])

          // Assert
          outcomes
          |> format_outcomes()
          |> should
          |> be_equal([
            "src/b.gleam Test.EveryModule error: seen: src/a.gleam, src/b.gleam",
          ])
          |> or_fail_with("Expected src/a.gleam seen, and silent")
        },
      ),
      it("skips only the rules a file names, by rule name", fn() {
        // Arrange
        let root =
          create_package_with("package-skip-one", [
            #("src/a.gleam", nested_source),
          ])
        let files = [
          CheckedFile(
            read_path: root <> "/src/a.gleam",
            report_path: "src/a.gleam",
            skipped_rules: [
              every_module_rule() |> set_severity(severity.Warn),
            ],
          ),
        ]

        // Act
        let outcomes =
          run_rules_on_package(files, [every_module_rule(), ..default_rules()])

        // Assert
        outcomes
        |> format_outcomes()
        |> should
        |> be_equal([
          "src/a.gleam Lint.NoNestedCase error: case nested inside case, factor it into a helper",
        ])
        |> or_fail_with(
          "Expected the module rule to report and the skipped one not",
        )
      }),
      it("gives an each-file check one file in each call", fn() {
        // Arrange
        let root =
          create_package_with("scope-each", [
            #("src/a.gleam", plain_source),
            #("src/b.gleam", plain_source),
          ])
        let files = create_checked_files(root, ["src/a.gleam", "src/b.gleam"])
        let each_file = every_module_rule() |> set_scope(EachFile)

        // Act
        let outcomes = run_rules_on_package(files, [each_file])

        // Assert
        outcomes
        |> format_outcomes()
        |> should
        |> be_equal([
          "src/a.gleam Test.EveryModule error: seen: src/a.gleam",
          "src/b.gleam Test.EveryModule error: seen: src/b.gleam",
        ])
        |> or_fail_with("Expected each call to see only its own file")
      }),
      it("runs an each-file check only on the files that do not skip it", fn() {
        // Arrange
        let root =
          create_package_with("scope-each-skip", [
            #("src/a.gleam", plain_source),
            #("src/b.gleam", plain_source),
          ])
        let each_file = every_module_rule() |> set_scope(EachFile)
        let files = [
          CheckedFile(
            read_path: root <> "/src/a.gleam",
            report_path: "src/a.gleam",
            skipped_rules: [each_file],
          ),
          create_checked_file(root, "src/b.gleam"),
          create_context_file(root, "src/b.gleam"),
        ]

        // Act
        let outcomes = run_rules_on_package(files, [each_file])

        // Assert
        outcomes
        |> format_outcomes()
        |> should
        |> be_equal(["src/b.gleam Test.EveryModule error: seen: src/b.gleam"])
        |> or_fail_with("Expected no call for the skipped or context file")
      }),
      it("gives a built-in rule the same result over all files together", fn() {
        // Arrange
        let root =
          create_package_with("scope-built-in-all", [
            #("src/a.gleam", plain_source),
            #("src/b.gleam", nested_source),
          ])
        let files = create_checked_files(root, ["src/a.gleam", "src/b.gleam"])
        let together = no_nested_case(max_depth: 1) |> set_scope(AllFiles)

        // Act
        let outcomes = run_rules_on_package(files, [together])

        // Assert
        outcomes
        |> format_outcomes()
        |> should
        |> be_equal([
          "src/b.gleam Lint.NoNestedCase error: case nested inside case, factor it into a helper",
        ])
        |> or_fail_with("Expected the nested case in src/b.gleam only")
      }),
      it("tells modules apart that share their last name segment", fn() {
        // Arrange
        let root =
          create_package_with("package-twins", [
            #("src/billing/user.gleam", plain_source),
            #("src/admin/user.gleam", plain_source),
            #("test/billing/user_test.gleam", plain_source),
          ])
        let files =
          create_checked_files(root, [
            "src/billing/user.gleam", "src/admin/user.gleam",
            "test/billing/user_test.gleam",
          ])

        // Act
        let outcomes = run_rules_on_package(files, [tested_module()])

        // Assert
        outcomes
        |> format_outcomes()
        |> should
        |> be_equal([
          "src/admin/user.gleam Team.TestedModule warn: " <> untested,
        ])
        |> or_fail_with("Expected only the untested admin/user module")
      }),
      it("sees a file under test as a test module", fn() {
        // Arrange
        let root =
          create_package_with("package-test-kind", [
            #("src/a.gleam", plain_source),
            #("test/a_test.gleam", plain_source),
          ])
        let files =
          create_checked_files(root, ["src/a.gleam", "test/a_test.gleam"])

        // Act
        let outcomes = run_rules_on_package(files, [tested_module()])

        // Assert
        outcomes
        |> format_outcomes()
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the test module to count as the test")
      }),
      it("applies a nolint comment to an all-files rule's finding", fn() {
        // Arrange
        let root =
          create_package_with("package-suppressed", [
            #("src/b.gleam", suppressed_source),
          ])
        let files = create_checked_files(root, ["src/b.gleam"])

        // Act
        let outcomes = run_rules_on_package(files, [tested_module()])

        // Assert
        outcomes
        |> format_outcomes()
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the nolint comment to remove the finding")
      }),
      it(
        "reports a nolint comment for an all-files rule that found nothing",
        fn() {
          // Arrange
          let root =
            create_package_with("package-stale", [
              #("src/a.gleam", suppressed_source),
              #("test/a_test.gleam", plain_source),
            ])
          let files =
            create_checked_files(root, ["src/a.gleam", "test/a_test.gleam"])

          // Act
          let outcomes = run_rules_on_package(files, [tested_module()])

          // Assert
          outcomes
          |> format_outcomes()
          |> should
          |> be_equal([
            "src/a.gleam nolint error: stale nolint suppression, no Team.TestedModule offense starts on line 1",
          ])
          |> or_fail_with("Expected the stale suppression to be an offense")
        },
      ),
      it("keeps a nolint comment inert in a file that skips its rule", fn() {
        // Arrange
        let root =
          create_package_with("package-inert", [
            #("src/b.gleam", suppressed_source),
          ])
        let files = [
          CheckedFile(
            read_path: root <> "/src/b.gleam",
            report_path: "src/b.gleam",
            skipped_rules: [tested_module()],
          ),
        ]

        // Act
        let outcomes = run_rules_on_package(files, [tested_module()])

        // Assert
        outcomes
        |> format_outcomes()
        |> should
        |> be_equal([])
        |> or_fail_with(
          "Expected the directive to be neither stale nor unknown",
        )
      }),
      it(
        "reports nothing for a context file, not even its nolint problems",
        fn() {
          // Arrange
          let root =
            create_package_with("package-quiet-context", [
              #("src/a.gleam", "// nolint:Team.Nope\n" <> nested_source),
            ])
          let files = [create_context_file(root, "src/a.gleam")]

          // Act
          let outcomes = run_rules_on_package(files, default_rules())

          // Assert
          outcomes
          |> format_outcomes()
          |> should
          |> be_equal([])
          |> or_fail_with("Expected a context file to report nothing")
        },
      ),
      it("runs no all-files check when one file does not parse", fn() {
        // Arrange
        let root =
          create_package_with("package-broken", [
            #("src/a.gleam", nested_source),
            #("src/b.gleam", broken_source),
          ])
        let files = create_checked_files(root, ["src/a.gleam", "src/b.gleam"])

        // Act
        let outcomes =
          run_rules_on_package(files, [every_module_rule(), ..default_rules()])

        // Assert
        outcomes
        |> format_outcomes()
        |> should
        |> be_equal([
          "src/a.gleam Lint.NoNestedCase error: case nested inside case, factor it into a helper",
          root <> "/src/b.gleam: could not parse " <> root <> "/src/b.gleam",
        ])
        |> or_fail_with(
          "Expected the module check, the parse error, and no package offense",
        )
      }),
      it("runs no all-files check when a context file cannot be read", fn() {
        // Arrange
        let root =
          create_package_with("package-missing", [
            #("src/a.gleam", plain_source),
          ])
        let files = [
          create_checked_file(root, "src/a.gleam"),
          create_context_file(root, "src/gone.gleam"),
        ]

        // Act
        let outcomes = run_rules_on_package(files, [every_module_rule()])

        // Assert
        outcomes
        |> format_outcomes()
        |> should
        |> be_equal([
          root
          <> "/src/gone.gleam: could not read "
          <> root
          <> "/src/gone.gleam",
        ])
        |> or_fail_with("Expected the read error and no package offense")
      }),
      it("returns no outcomes for an empty package", fn() {
        // Arrange
        let files = []

        // Act
        let outcomes = run_rules_on_package(files, [every_module_rule()])

        // Assert
        outcomes
        |> should
        |> be_equal([])
        |> or_fail_with("Expected no outcomes")
      }),
      it("keeps the results of the built-in rules the same", fn() {
        // Arrange
        let root =
          create_package_with("package-same", [
            #("src/grade.gleam", nested_source),
          ])
        let path = root <> "/src/grade.gleam"
        let files = [
          CheckedFile(read_path: path, report_path: path, skipped_rules: []),
        ]
        let single = run_rules_on_file(path, default_rules())

        // Act
        let outcomes = run_rules_on_package(files, default_rules())

        // Assert
        outcomes
        |> list.map(get_report)
        |> should
        |> be_equal([single])
        |> or_fail_with("Expected the package run to match the one-file run")
      }),
      it("gives an all-files rule only the file of a one-file run", fn() {
        // Arrange
        let root =
          create_package_with("package-one-file", [
            #("src/a.gleam", plain_source),
          ])
        let path = root <> "/src/a.gleam"

        // Act
        let result = run_rules_on_file(path, [every_module_rule()])

        // Assert
        result
        |> get_messages()
        |> should
        |> be_equal(Ok(["seen: " <> path]))
        |> or_fail_with("Expected the package of the one file")
      }),
      it("gives an all-files rule only the snapshot of a snapshot run", fn() {
        // Arrange
        let snapshot = snapshots.create_snapshot([plain_source])

        // Act
        let offenses = run_rules([every_module_rule()], snapshot)

        // Assert
        offenses
        |> snapshots.offense_messages()
        |> should
        |> be_equal(["seen: test.gleam"])
        |> or_fail_with("Expected the package of the one snapshot")
      }),
    ]),
    group("the command", [
      it("reports an all-files rule's finding in the file it names", fn() {
        // Arrange
        let root =
          create_package_with("package-cli-second", [
            #("src/a.gleam", plain_source),
            #("src/b.gleam", plain_source),
            #("test/a_test.gleam", plain_source),
          ])

        // Act
        let result =
          [root]
          |> should
          |> run_cli_with([tested_module()])

        // Assert
        result
        |> output()
        |> be_equal(
          root
          <> "/src/b.gleam:1:1: [Team.TestedModule: warn] "
          <> untested
          <> "\n1 offense(s)",
        )
        |> or_fail_with("Expected the offense in src/b.gleam")
      }),
      it("sees the whole package when one path is given", fn() {
        // Arrange
        let root =
          create_package_with("package-cli-one-path", [
            #("src/a.gleam", plain_source),
            #("src/b.gleam", plain_source),
            #("test/a_test.gleam", plain_source),
          ])

        // Act
        let result =
          [root <> "/src/a.gleam"]
          |> should
          |> run_cli_with([tested_module()])

        // Assert
        result
        |> output()
        |> be_equal("0 offense(s)")
        |> or_fail_with(
          "Expected the test module outside the path to count, and src/b.gleam to report nothing",
        )
      }),
      it("reports only in the given path, with the whole package seen", fn() {
        // Arrange
        let root =
          create_package_with("package-cli-seen", [
            #("src/a.gleam", plain_source),
            #("test/a_test.gleam", plain_source),
          ])

        // Act
        let result =
          [root <> "/test"]
          |> should
          |> run_cli_with([every_module_rule()])

        // Assert
        result
        |> output()
        |> be_equal(
          root
          <> "/test/a_test.gleam:1:1: [Test.EveryModule: error] seen: src/a.gleam, test/a_test.gleam"
          <> "\n1 offense(s)",
        )
        |> or_fail_with("Expected one offense that saw both modules")
      }),
      it("keeps a file a rule's exclude covers in the package, silent", fn() {
        // Arrange
        let root =
          create_package_with("package-cli-rule-exclude", [
            #("src/a.gleam", plain_source),
            #("src/b.gleam", plain_source),
          ])

        // Act
        let result =
          [root]
          |> should
          |> run_cli_with([tested_module() |> set_exclude(["src/b.gleam"])])

        // Assert
        result
        |> output()
        |> be_equal(
          root
          <> "/src/a.gleam:1:1: [Team.TestedModule: warn] "
          <> untested
          <> "\n1 offense(s)",
        )
        |> or_fail_with("Expected src/b.gleam to report nothing")
      }),
      it("leaves a file the run's exclude covers out of the package", fn() {
        // Arrange
        let root =
          create_package_with("package-cli-exclude", [
            #("src/a.gleam", plain_source),
            #("test/a_test.gleam", plain_source),
          ])

        // Act
        let result =
          [root]
          |> should
          |> run_cli_with_standards(
            standards.create_standards([tested_module()])
            |> standards.set_exclude(["test/**"]),
          )

        // Assert
        result
        |> output()
        |> be_equal(
          root
          <> "/src/a.gleam:1:1: [Team.TestedModule: warn] "
          <> untested
          <> "\n1 offense(s)",
        )
        |> or_fail_with("Expected the excluded test module to be unseen")
      }),
      it(
        "keeps a nolint comment inert where a rule's exclude covers the file",
        fn() {
          // Arrange
          let root =
            create_package_with("package-cli-inert", [
              #("src/a.gleam", "// nolint:Team.TestedModule -- a fixture\n"),
              #(
                "src/b.gleam",
                "pub fn get_one() -> Int { 1 } // nolint:Team.TestedModule -- generated code\n",
              ),
              #("test/a_test.gleam", plain_source),
            ])

          // Act
          let result =
            [root <> "/src/b.gleam"]
            |> should
            |> run_cli_with([tested_module() |> set_exclude(["src/b.gleam"])])

          // Assert
          result
          |> output()
          |> be_equal("0 offense(s)")
          |> or_fail_with(
            "Expected the directive to be neither stale nor unknown",
          )
        },
      ),
      it("turns a team's rule off with its severity", fn() {
        // Arrange
        let root =
          create_package_with("package-cli-off", [
            #("src/a.gleam", plain_source),
          ])

        // Act
        let result =
          [root]
          |> should
          |> run_cli_with([tested_module() |> set_severity(severity.Off)])

        // Assert
        result
        |> output()
        |> be_equal("0 offense(s)")
        |> or_fail_with("Expected the off severity to turn it off")
      }),
      it(
        "fails with a diagnostic when a file outside the path does not parse",
        fn() {
          // Arrange
          let root =
            create_package_with("package-cli-broken", [
              #("src/a.gleam", plain_source),
              #("src/b.gleam", broken_source),
            ])

          // Act
          let result =
            [root <> "/src/a.gleam"]
            |> should
            |> run_cli_with([tested_module()])

          // Assert
          result
          |> exit_code()
          |> be_equal(2)
          |> or_fail_with("Expected exit 2 for the file that does not parse")
        },
      ),
      it("names the file that stopped the all-files rules", fn() {
        // Arrange
        let root =
          create_package_with("package-cli-broken-text", [
            #("src/a.gleam", plain_source),
            #("src/b.gleam", broken_source),
          ])

        // Act
        let result =
          [root <> "/src/a.gleam"]
          |> should
          |> run_cli_with([tested_module()])

        // Assert
        result
        |> output()
        |> be_equal(
          root
          <> "/src/b.gleam:1:17: could not parse: unexpected token \"{\"\n0 offense(s)\n1 diagnostic(s)",
        )
        |> or_fail_with("Expected the parse diagnostic and no package offense")
      }),
      it("reads no file outside the paths when no all-files rule is on", fn() {
        // Arrange
        let root =
          create_package_with("package-cli-module-only", [
            #("src/a.gleam", plain_source),
            #("src/b.gleam", broken_source),
          ])

        // Act
        let result =
          [root <> "/src/a.gleam"]
          |> should
          |> run_cli_with(default_rules())

        // Assert
        result
        |> output()
        |> be_equal("0 offense(s)")
        |> or_fail_with("Expected the module rules to read only src/a.gleam")
      }),
      it("runs an all-files rule over a package with no modules", fn() {
        // Arrange
        let root = create_package_with("package-cli-empty", [])

        // Act
        let result =
          [root]
          |> should
          |> run_cli_with([tested_module()])

        // Assert
        result
        |> output()
        |> be_equal("0 offense(s)")
        |> or_fail_with("Expected nothing to report")
      }),
      it("gives an each-file rule only the file it reports on", fn() {
        // Arrange
        let root =
          create_package_with("scope-cli-each", [
            #("src/a.gleam", plain_source),
            #("src/b.gleam", broken_source),
          ])

        // Act
        let result =
          [root <> "/src/a.gleam"]
          |> should
          |> run_cli_with([every_module_rule() |> set_scope(EachFile)])

        // Assert
        result
        |> output()
        |> be_equal(
          root
          <> "/src/a.gleam:1:1: [Test.EveryModule: error] seen: src/a.gleam\n1 offense(s)",
        )
        |> or_fail_with("Expected one file seen and the other file unread")
      }),
      it("explains a rule of the run", fn() {
        // Arrange
        let root = create_package_with("package-cli-explain", [])

        // Act
        let result =
          ["--explain", "Team.TestedModule", root]
          |> should
          |> run_cli_with([tested_module()])

        // Assert
        result
        |> output()
        |> be_equal(
          "Team.TestedModule: warn, all files\n"
          <> "Every module under src has a test module under test.\n"
          <> "https://example.com/standards#tested-module",
        )
        |> or_fail_with("Expected the explanation of the team's rule")
      }),
    ]),
    group("the module name a rule gets", [
      it("names each module as an import writes it, with its kind", fn() {
        // Arrange: the run starts in the repo, outside this package.
        let root =
          create_package_with("module-names", [
            #("src/shop.gleam", plain_source),
            #("src/shop/cart/item.gleam", plain_source),
            #("src/test/helper.gleam", plain_source),
            #("test/shop/cart_test.gleam", plain_source),
            #("dev/shop_dev.gleam", plain_source),
          ])

        // Act
        let result =
          [root]
          |> should
          |> run_cli_with([module_names_rule()])

        // Assert
        result
        |> output()
        |> be_equal(
          root
          <> "/dev/shop_dev.gleam:1:1: [Test.ModuleNames: error] shop_dev dev\n"
          <> root
          <> "/src/shop.gleam:1:1: [Test.ModuleNames: error] shop source\n"
          <> root
          <> "/src/shop/cart/item.gleam:1:1: [Test.ModuleNames: error] shop/cart/item source\n"
          <> root
          <> "/src/test/helper.gleam:1:1: [Test.ModuleNames: error] test/helper source\n"
          <> root
          <> "/test/shop/cart_test.gleam:1:1: [Test.ModuleNames: error] shop/cart_test test\n"
          <> "5 offense(s)",
        )
        |> or_fail_with("Expected the import names and the kinds")
      }),
      it("names a module the same when one file of it is the path", fn() {
        // Arrange
        let root =
          create_package_with("module-name-one-file", [
            #("src/shop/cart/item.gleam", plain_source),
          ])

        // Act
        let result =
          [root <> "/src/shop/cart/item.gleam"]
          |> should
          |> run_cli_with([module_names_rule()])

        // Assert
        result
        |> output()
        |> be_equal(
          root
          <> "/src/shop/cart/item.gleam:1:1: [Test.ModuleNames: error] shop/cart/item source\n1 offense(s)",
        )
        |> or_fail_with("Expected the nested module name")
      }),
      it("lets an all-files rule match imports to module names", fn() {
        // Arrange: shop imports shop/cart, the test and dev modules import
        // shop, and nothing imports shop/unused.
        let root =
          create_package_with("module-imports", [
            #(
              "src/shop.gleam",
              "import shop/cart\n\npub fn run() -> Int {\n  cart.get_one()\n}\n",
            ),
            #("src/shop/cart.gleam", plain_source),
            #("src/shop/unused.gleam", plain_source),
            #(
              "test/shop_test.gleam",
              "import shop\n\npub fn run_test() -> Int {\n  shop.run()\n}\n",
            ),
            #(
              "dev/shop_dev.gleam",
              "import shop\n\npub fn main() -> Int {\n  shop.run()\n}\n",
            ),
          ])

        // Act
        let result =
          [root]
          |> should
          |> run_cli_with([unimported_module_rule()])

        // Assert
        result
        |> output()
        |> be_equal(
          root
          <> "/src/shop/unused.gleam:1:1: [Test.UnimportedModule: error] nothing imports this module\n1 offense(s)",
        )
        |> or_fail_with("Expected only the module that nothing imports")
      }),
      it("keeps the whole path of a file in no source folder", fn() {
        // Arrange
        let root =
          create_package_with("module-name-no-folder", [
            #("scripts/tool.gleam", plain_source),
          ])

        // Act
        let result =
          [root]
          |> should
          |> run_cli_with([module_names_rule()])

        // Assert
        result
        |> output()
        |> be_equal(
          root
          <> "/scripts/tool.gleam:1:1: [Test.ModuleNames: error] scripts/tool source\n1 offense(s)",
        )
        |> or_fail_with("Expected the path without .gleam")
      }),
    ]),
  ])
}

fn create_checked_files(
  root: String,
  paths: List(String),
) -> List(PackageFile) {
  list.map(paths, create_checked_file(root, _))
}

fn create_checked_file(root: String, path: String) -> PackageFile {
  CheckedFile(
    read_path: root <> "/" <> path,
    report_path: path,
    skipped_rules: [],
  )
}

fn create_context_file(root: String, path: String) -> PackageFile {
  ContextFile(read_path: root <> "/" <> path, report_path: path)
}

fn get_report(
  outcome: FileOutcome,
) -> Result(LintReport, DreamError(StandardsError)) {
  outcome.report
}

fn get_messages(
  result: Result(LintReport, DreamError(StandardsError)),
) -> Result(List(String), DreamError(StandardsError)) {
  result.map(result, get_offense_messages)
}

fn get_offense_messages(report: LintReport) -> List(String) {
  snapshots.offense_messages(report.offenses)
}
