//// The command of a package, and `run_standards`, which runs the same
//// check in a program and gives the result.

import dream_quality.{set_name}
import dream_quality/command.{run_standards}
import dream_quality/reporter.{
  create_agent_reporter, create_sarif_reporter, create_terminal_reporter,
  format_result,
}
import dream_quality/result.{get_diagnostics, get_exit_code}
import dream_quality/rules/code.{no_nested_case}
import dream_quality/standards.{add_rule, create_standards, set_exclude}
import dream_test/matchers.{be_equal, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/commands.{
  LinedStandards, Printed, create_lined_standards, run_in_vm,
  run_standards_in_vm,
}
import fixtures/golden_files.{parse_sarif}
import fixtures/projects.{create_package_with}
import fixtures/reporters.{create_line_reporter}
import matchers/diagnostic_messages.{diagnostic_messages}
import simplifile.{get_files}
import snippets/problem_files.{run_problem_files}

const nested_source =
  "pub fn grade(score: Int, bonus: Int) -> String {
  case score > 50 {
    True -> case bonus > 10 {
      True -> \"high\"
      _ -> \"low\"
    }
    _ -> \"high\"
  }
}
"

const clean_source =
  "pub fn grade(score: Int) -> String {
  case score > 50 {
    True -> \"high\"
    False -> \"low\"
  }
}
"

pub fn tests() -> TestSuite {
  describe("command", [
    it("gives the files with problems to the program", fn() {
      // Arrange
      let root =
        create_package_with("standards-files", [
          #("src/grade.gleam", nested_source),
          #("src/clean.gleam", clean_source),
        ])

      // Act
      let files = run_problem_files(root:)

      // Assert
      files
      |> should
      |> be_equal([root <> "/src/grade.gleam"])
      |> or_fail_with("Expected only the file with the nested case")
    }),
    it("gives the problems that the command prints", fn() {
      // Arrange
      let root =
        create_package_with("standards-same", [
          #("src/grade.gleam", nested_source),
          #("src/other/grade.gleam", nested_source),
        ])

      // Act
      let printed =
        run_in_vm(
          arguments: ["--reporter=lines"],
          standards: LinedStandards(root:),
        )

      // Assert
      printed.output
      |> should
      |> be_equal(format_result(
        create_line_reporter(),
        run_standards(create_lined_standards(root)),
      ))
      |> or_fail_with("Expected the problems of the command")
    }),
    it("prints the text of the terminal reporter of the same run", fn() {
      // Arrange
      let root =
        create_package_with("standards-terminal", [
          #("src/grade.gleam", nested_source),
          #("src/clean.gleam", clean_source),
        ])

      // Act
      let printed = run_in_vm(arguments: [], standards: LinedStandards(root:))

      // Assert
      printed.output
      |> should
      |> be_equal(format_result(
        create_terminal_reporter(),
        run_standards(create_lined_standards(root)),
      ))
      |> or_fail_with("Expected the terminal report of the run")
    }),
    it("prints nothing when the lines reporter finds no problems", fn() {
      // Arrange
      let root =
        create_package_with("empty-lines", [
          #("src/clean.gleam", clean_source),
        ])

      // Act
      let printed =
        run_in_vm(
          arguments: ["--reporter=lines"],
          standards: LinedStandards(root:),
        )

      // Assert
      printed
      |> should
      |> be_equal(Printed(exit_code: 0, output: "", errors: ""))
      |> or_fail_with("A clean project has no problem lines")
    }),
    it("prints the text of the agent reporter of the same run", fn() {
      // Arrange
      let root =
        create_package_with("standards-agent", [
          #("src/grade.gleam", nested_source),
          #("src/clean.gleam", clean_source),
        ])

      // Act
      let printed =
        run_in_vm(
          arguments: ["--reporter=agent"],
          standards: LinedStandards(root:),
        )

      // Assert
      printed.output
      |> should
      |> be_equal(format_result(
        create_agent_reporter(),
        run_standards(create_lined_standards(root)),
      ))
      |> or_fail_with("Expected the agent report of the run")
    }),
    it("prints the text of the SARIF reporter of the same run", fn() {
      // Arrange
      let root =
        create_package_with("standards-sarif", [
          #("src/grade.gleam", nested_source),
          #("src/clean.gleam", clean_source),
        ])

      // Act
      let printed =
        run_in_vm(
          arguments: ["--reporter=sarif"],
          standards: LinedStandards(root:),
        )

      // Assert
      parse_sarif(printed.output)
      |> should
      |> be_equal(
        parse_sarif(format_result(
          create_sarif_reporter(),
          run_standards(create_lined_standards(root)),
        )),
      )
      |> or_fail_with("Expected the SARIF log of the run, apart from its times")
    }),
    it("gives the exit code that the command ends with", fn() {
      // Arrange
      let root =
        create_package_with("standards-exit", [
          #("src/grade.gleam", nested_source),
        ])

      // Act
      let printed = run_in_vm(arguments: [], standards: LinedStandards(root:))

      // Assert
      printed.exit_code
      |> should
      |> be_equal(get_exit_code(run_standards(create_lined_standards(root))))
      |> or_fail_with("Expected the exit code of the command")
    }),
    it("gives exit code 1 for a problem", fn() {
      // Arrange
      let root =
        create_package_with("standards-one", [
          #("src/grade.gleam", nested_source),
        ])

      // Act
      let run = run_standards(create_lined_standards(root))

      // Assert
      get_exit_code(run)
      |> should
      |> be_equal(1)
      |> or_fail_with("Expected exit code 1 for the nested case")
    }),
    it("gives exit code 0 for a package with no problem", fn() {
      // Arrange
      let root =
        create_package_with("standards-clean", [
          #("src/grade.gleam", clean_source),
        ])

      // Act
      let run = run_standards(create_lined_standards(root))

      // Assert
      get_exit_code(run)
      |> should
      |> be_equal(0)
      |> or_fail_with("Expected exit code 0 for a clean package")
    }),
    it("gives exit code 2 for a rule with a wrong name", fn() {
      // Arrange
      let standards =
        create_standards()
        |> add_rule(no_nested_case(max_depth: 1) |> set_name("nested"))

      // Act
      let run = run_standards(standards)

      // Assert
      get_exit_code(run)
      |> should
      |> be_equal(2)
      |> or_fail_with("Expected exit code 2 for the wrong name")
    }),
    it("gives a diagnostic for a rule with a wrong name", fn() {
      // Arrange
      let standards =
        create_standards()
        |> add_rule(no_nested_case(max_depth: 1) |> set_name("nested"))

      // Act
      let run = run_standards(standards)

      // Assert
      get_diagnostics(run)
      |> should
      |> diagnostic_messages()
      |> be_equal([
        "the rule name \"nested\" must have the form Department.Name, with only letters, digits and underscores in each part",
      ])
      |> or_fail_with("Expected the diagnostic of the wrong name")
    }),
    it("gives exit code 2 for a pattern that matches no file", fn() {
      // Arrange
      let root =
        create_package_with("standards-pattern", [
          #("src/grade.gleam", clean_source),
        ])
      let standards =
        create_lined_standards(root)
        |> set_exclude(["src/missing/**"])

      // Act
      let run = run_standards(standards)

      // Assert
      get_exit_code(run)
      |> should
      |> be_equal(2)
      |> or_fail_with("Expected exit code 2 for the pattern")
    }),
    it("gives a diagnostic for a pattern that matches no file", fn() {
      // Arrange
      let root =
        create_package_with("standards-pattern-text", [
          #("src/grade.gleam", clean_source),
        ])
      let standards =
        create_lined_standards(root)
        |> set_exclude(["src/missing/**"])

      // Act
      let run = run_standards(standards)

      // Assert
      get_diagnostics(run)
      |> should
      |> diagnostic_messages()
      |> be_equal([
        "exclude pattern \"src/missing/**\" matches no file of the package",
      ])
      |> or_fail_with("Expected the diagnostic of the pattern")
    }),
    it("gives exit code 2 when no rule checks the code", fn() {
      // Arrange
      let standards = create_standards()

      // Act
      let run = run_standards(standards)

      // Assert
      get_exit_code(run)
      |> should
      |> be_equal(2)
      |> or_fail_with("Expected exit code 2 with no rule")
    }),
    it("gives a diagnostic when no rule checks the code", fn() {
      // Arrange
      let standards = create_standards()

      // Act
      let run = run_standards(standards)

      // Assert
      get_diagnostics(run)
      |> should
      |> diagnostic_messages()
      |> be_equal([
        "No rule that checks the code is on, so nothing was checked: the four rules of the exceptions only check the nolint comments for other rules. Add a rule to your standards with add_rule, such as add_rule(no_nested_case(max_depth: 1)) from dream_quality/rules/code.",
      ])
      |> or_fail_with("Expected the diagnostic of no rule")
    }),
    it("prints nothing and does not end the program", fn() {
      // Arrange
      let root =
        create_package_with("standards-quiet", [
          #("src/grade.gleam", nested_source),
        ])

      // Act
      let printed = run_standards_in_vm(LinedStandards(root:))

      // Assert
      printed
      |> should
      |> be_equal(Printed(exit_code: 0, output: "", errors: ""))
      |> or_fail_with("Expected no output, and the end of main")
    }),
    it("writes no file", fn() {
      // Arrange
      let root =
        create_package_with("standards-no-write", [
          #("src/grade.gleam", nested_source),
        ])
      let before = get_files(root)

      // Act
      let _run = run_standards(create_lined_standards(root))

      // Assert
      get_files(root)
      |> should
      |> be_equal(before)
      |> or_fail_with("Expected the same files after the run")
    }),
  ])
}
