//// The reporters of the tool, and the reporters of a team: a program gives
//// one and the result of `run_standards` to `format_result`, and gets the
//// text that the command prints.

import dream_quality/reporter.{
  create_agent_reporter, create_reporter, create_sarif_reporter,
  create_terminal_reporter, format_result, get_name,
}
import dream_quality/result.{create_run_result}
import dream_test/matchers.{be_equal, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/commands.{
  NoNestedCase, RootedStandards, create_standards_of, run_in_vm,
  run_print_report_in_vm,
}
import fixtures/golden_files.{parse_sarif}
import fixtures/packages.{create_package_with}
import fixtures/team_reporters.{format_count}
import gleam/result.{map} as _
import simplifile.{read}
import snippets/doc/agent_report.{format_agent_report}
import snippets/doc/print_report.{print_report}
import snippets/doc/sarif_log.{save_sarif_log}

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

pub fn tests() -> TestSuite {
  describe("reporter", [
    it("names the terminal reporter terminal", fn() {
      // Arrange
      let reporter = create_terminal_reporter()

      // Act
      let name = get_name(reporter)

      // Assert
      name
      |> should
      |> be_equal("terminal")
      |> or_fail_with("Expected the name that --reporter= takes")
    }),
    it("names the agent reporter agent", fn() {
      // Arrange
      let reporter = create_agent_reporter()

      // Act
      let name = get_name(reporter)

      // Assert
      name
      |> should
      |> be_equal("agent")
      |> or_fail_with("Expected the name that --reporter= takes")
    }),
    it("names the SARIF reporter sarif", fn() {
      // Arrange
      let reporter = create_sarif_reporter()

      // Act
      let name = get_name(reporter)

      // Assert
      name
      |> should
      |> be_equal("sarif")
      |> or_fail_with("Expected the name that --reporter= takes")
    }),
    it("formats a result with the function of a reporter of the team", fn() {
      // Arrange
      let reporter = create_reporter(name: "count", format: format_count)
      let run = create_run_result(rules: [], problems: [], diagnostics: [])

      // Act
      let text = format_result(reporter, run)

      // Assert
      text
      |> should
      |> be_equal("0")
      |> or_fail_with("Expected the count of no problem")
    }),
    it("prints the text that the command prints", fn() {
      // Arrange
      let root =
        create_package_with("reporter-print", [
          #("src/grade.gleam", nested_source),
        ])
      let standards =
        RootedStandards(rules: [NoNestedCase(max_depth: 1)], root:)

      // Act
      let printed = run_print_report_in_vm(standards)

      // Assert
      printed.output
      |> should
      |> be_equal(run_in_vm(arguments: [], standards:).output)
      |> or_fail_with("Expected the terminal report of the command")
    }),
    it("gives the exit code of the run after it prints the report", fn() {
      // Arrange
      let root =
        create_package_with("reporter-print-exit", [
          #("src/grade.gleam", nested_source),
        ])
      let standards =
        create_standards_of(RootedStandards(
          rules: [NoNestedCase(max_depth: 1)],
          root:,
        ))

      // Act
      let exit_code = print_report(standards)

      // Assert
      exit_code
      |> should
      |> be_equal(1)
      |> or_fail_with("Expected exit code 1 for the nested case")
    }),
    it("gives the text that --reporter=agent prints", fn() {
      // Arrange
      let root =
        create_package_with("reporter-agent", [
          #("src/grade.gleam", nested_source),
        ])
      let standards =
        RootedStandards(rules: [NoNestedCase(max_depth: 1)], root:)

      // Act
      let text = format_agent_report(create_standards_of(standards))

      // Assert
      text
      |> should
      |> be_equal(run_in_vm(arguments: ["--reporter=agent"], standards:).output)
      |> or_fail_with("Expected the agent report of the command")
    }),
    it("writes the log that --reporter=sarif prints", fn() {
      // Arrange
      let root =
        create_package_with("reporter-sarif", [
          #("src/grade.gleam", nested_source),
        ])
      let standards =
        RootedStandards(rules: [NoNestedCase(max_depth: 1)], root:)
      let path = root <> "/results.sarif"
      let _saved = save_sarif_log(create_standards_of(standards), to: path)

      // Act
      let log = read(path) |> map(parse_sarif)

      // Assert
      log
      |> should
      |> be_equal(
        Ok(parse_sarif(
          run_in_vm(arguments: ["--reporter=sarif"], standards:).output,
        )),
      )
      |> or_fail_with("Expected the SARIF log of the command")
    }),
  ])
}
