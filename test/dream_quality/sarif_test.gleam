//// The SARIF reporter, against the schema file of OASIS and against the
//// parts of a log that a reader of SARIF counts on: the column unit, the
//// URI of a path, the braces of a message and the version of the tool.

import dream_quality.{set_link}
import dream_quality/reporter.{create_sarif_reporter}
import dream_quality/standards.{add_rule, create_standards, set_paths, set_root}
import dream_test/matchers.{be_equal, be_true, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, group, it}
import fixtures/json_schema.{load_sarif_problems}
import fixtures/projects.{create_package_with}
import fixtures/rules.{line_rule, message_rule, span_rule}
import fixtures/sarif_logs.{
  create_log_at, get_first, get_first_result, get_pointers, get_start_column,
  get_uri, load_golden_problems, load_package_version, run_sarif_log,
  unicode_end, unicode_standards, unicode_start,
}
import fixtures/standards_runs.{run_with_reporter, run_with_terminal}
import gleam/dynamic.{nil}
import gleam/dynamic/decode.{at, run}
import gleam/json.{parse}
import gleam/list.{length}
import gleam/result.{unwrap}
import gleam/string.{contains, ends_with, replace, starts_with}
import simplifile.{current_directory}

pub fn tests() -> TestSuite {
  describe("the SARIF reporter", [
    group("the schema of OASIS", [
      it("finds no problem in a SARIF log of the tool", fn() {
        // Arrange
        let root =
          create_package_with("sarif-valid", [
            #("src/a b%c/é.gleam", unicode_source),
          ])

        // Act
        let outcome =
          run_with_reporter(
            unicode_standards() |> set_root(root),
            create_sarif_reporter(),
          )

        // Assert
        outcome.output
        |> load_sarif_problems
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the log to conform to the schema")
      }),
      it(
        "finds no problem in a log whose rule link has every URI delimiter",
        fn() {
          // Arrange
          let root =
            create_package_with("sarif-link", [#("src/a.gleam", unicode_source)])
          let standards =
            create_standards()
            |> add_rule(
              span_rule(start: unicode_start, end: unicode_end)
              |> set_link("https://example.com/(a)!$'*+,;=@~:[b]?c=%20#d"),
            )

          // Act
          let outcome =
            run_with_reporter(
              standards |> set_root(root),
              create_sarif_reporter(),
            )

          // Assert
          outcome.output
          |> load_sarif_problems
          |> should
          |> be_equal([])
          |> or_fail_with("Expected the link to conform to the schema")
        },
      ),
      it("finds no problem in any SARIF log in test/golden", fn() {
        // Act
        let problems = load_golden_problems()

        // Assert
        problems
        |> should
        |> be_equal([])
        |> or_fail_with("Expected each golden log to conform to the schema")
      }),
      it("finds a log without its version", fn() {
        // Arrange
        let log = "{\"runs\":[]}"

        // Act
        let problems = load_sarif_problems(log)

        // Assert
        problems
        |> should
        |> be_equal([": version is required"])
        |> or_fail_with("Expected the missing version")
      }),
      it("finds a property that the schema does not allow", fn() {
        // Arrange
        let log =
          "{\"version\":\"2.1.0\",\"runs\":[{\"tool\":{\"driver\":{\"name\":\"t\"}},\"extra\":1}]}"

        // Act
        let problems = load_sarif_problems(log)

        // Assert
        problems
        |> should
        |> be_equal(["/runs/0: extra is not allowed"])
        |> or_fail_with("Expected the extra property")
      }),
      it("finds a line number below 1", fn() {
        // Arrange
        let log =
          create_log_at("a.gleam")
          |> replace("\"startLine\":1", "\"startLine\":0")

        // Act
        let problems = load_sarif_problems(log)

        // Assert
        problems
        |> get_pointers
        |> should
        |> be_equal([
          "/runs/0/results/0/locations/0/physicalLocation/region/startLine",
        ])
        |> or_fail_with("Expected the line below the minimum")
      }),
      it("finds a space in a URI", fn() {
        // Arrange
        let log = create_log_at("a b.gleam")

        // Act
        let problems = load_sarif_problems(log)

        // Assert
        problems
        |> get_pointers
        |> should
        |> be_equal([
          "/runs/0/results/0/locations/0/physicalLocation/artifactLocation/uri",
        ])
        |> or_fail_with("Expected the space to break the URI")
      }),
      it("finds a letter outside ASCII in a URI", fn() {
        // Arrange
        let log = create_log_at("é.gleam")

        // Act
        let problems = load_sarif_problems(log)

        // Assert
        problems
        |> get_pointers
        |> should
        |> be_equal([
          "/runs/0/results/0/locations/0/physicalLocation/artifactLocation/uri",
        ])
        |> or_fail_with("Expected the letter to break the URI")
      }),
      it("finds a % that does not start an escape in a URI", fn() {
        // Arrange
        let log = create_log_at("100%.gleam")

        // Act
        let problems = load_sarif_problems(log)

        // Assert
        problems
        |> get_pointers
        |> should
        |> be_equal([
          "/runs/0/results/0/locations/0/physicalLocation/artifactLocation/uri",
        ])
        |> or_fail_with("Expected the bare % to break the URI")
      }),
      it("finds a log that is not JSON", fn() {
        // Act
        let problems = load_sarif_problems("Exceptions: 1 in 1 file")

        // Assert
        problems
        |> length
        |> should
        |> be_equal(1)
        |> or_fail_with("Expected one problem for text that is not JSON")
      }),
    ]),
    group("columns", [
      it("counts the column in UTF-16 code units", fn() {
        // Arrange
        let root =
          create_package_with("sarif-column", [
            #("src/a.gleam", unicode_source),
          ])

        // Act
        let log = run_sarif_log(unicode_standards() |> set_root(root))

        // Assert
        log
        |> get_start_column
        |> should
        |> be_equal(17)
        |> or_fail_with("Expected 16 code units before the column")
      }),
      it("keeps the column in graphemes in the terminal", fn() {
        // Arrange
        let root =
          create_package_with("sarif-terminal-column", [
            #("src/a.gleam", unicode_source),
          ])

        // Act
        let outcome = run_with_terminal(unicode_standards() |> set_root(root))

        // Assert
        outcome.output
        |> contains("/src/a.gleam:2:12: [Test.Span] span")
        |> should
        |> be_true
        |> or_fail_with("Expected 11 graphemes before the column")
      }),
    ]),
    group("paths", [
      it("encodes a space, a % and a letter outside ASCII in a path", fn() {
        // Arrange
        let root =
          create_package_with("sarif-paths", [
            #("src/a b%c/é.gleam", clean),
          ])
        let standards = create_standards() |> add_rule(message_rule("m"))

        // Act
        let log = run_sarif_log(standards |> set_root(root))

        // Assert
        log
        |> get_uri
        |> should
        |> be_equal("build/test-cli-sarif-paths/src/a%20b%25c/%C3%A9.gleam")
        |> or_fail_with("Expected each byte outside the URI set encoded")
      }),
      it("gives an absolute path as a file URI", fn() {
        // Arrange
        let root =
          create_package_with("sarif-absolute", [#("src/a.gleam", clean)])
        let assert Ok(here) = current_directory()
        let standards = create_standards() |> add_rule(message_rule("m"))

        // Act
        let uri =
          run_sarif_log(standards |> set_root(here <> "/" <> root)) |> get_uri

        // Assert
        {
          starts_with(uri, "file:///")
          && ends_with(uri, "/build/test-cli-sarif-absolute/src/a.gleam")
        }
        |> should
        |> be_true
        |> or_fail_with("Expected a file URI, got " <> uri)
      }),
      it("gives a file that is not Gleam a location with no region", fn() {
        // Arrange
        let standards = create_standards() |> add_rule(message_rule("m"))

        // Act
        let log =
          run_sarif_log(standards |> set_paths(["fixtures/cli/notes.txt"]))

        // Assert
        log
        |> get_first("runs")
        |> get_first("invocations")
        |> get_first("toolExecutionNotifications")
        |> get_first("locations")
        |> should
        |> be_equal(
          parse(
            "{\"physicalLocation\":{\"artifactLocation\":{\"uri\":\"fixtures/cli/notes.txt\"}}}",
            decode.dynamic,
          )
          |> unwrap(nil()),
        )
        |> or_fail_with("Expected a URI and no region")
      }),
    ]),
    group("messages and the tool", [
      it("doubles each brace of a message", fn() {
        // Arrange
        let root =
          create_package_with("sarif-braces", [#("src/a.gleam", clean)])
        let standards =
          create_standards() |> add_rule(message_rule("use {0} or {{x}}"))

        // Act
        let log = run_sarif_log(standards |> set_root(root))

        // Assert
        log
        |> get_first_result
        |> run(at(["message", "text"], decode.string))
        |> should
        |> be_equal(Ok("use {{0}} or {{{{x}}}}"))
        |> or_fail_with("Expected each brace doubled")
      }),
      it("gives no result for a problem under an exception", fn() {
        // Arrange
        let root =
          create_package_with("sarif-exception", [
            #(
              "src/a.gleam",
              "pub fn get_one() -> Int {\n  // nolint:Test.Line -- one team keeps it\n  1\n}\n",
            ),
          ])
        let standards = create_standards() |> add_rule(line_rule(3))

        // Act
        let log = run_sarif_log(standards |> set_root(root))

        // Assert
        log
        |> get_first("runs")
        |> run(at(["results"], decode.list(decode.dynamic)))
        |> should
        |> be_equal(Ok([]))
        |> or_fail_with(
          "Expected no result for the problem under the exception",
        )
      }),
      it("gives the version of the package as the version of the tool", fn() {
        // Arrange
        let root =
          create_package_with("sarif-version", [#("src/a.gleam", clean)])
        let standards = create_standards() |> add_rule(message_rule("m"))

        // Act
        let log = run_sarif_log(standards |> set_root(root))

        // Assert
        log
        |> get_first("runs")
        |> run(at(["tool", "driver", "version"], decode.string))
        |> should
        |> be_equal(Ok(load_package_version()))
        |> or_fail_with("Expected the version in gleam.toml")
      }),
    ]),
  ])
}

/// Line 2 holds, before `get_x`, two spaces, a quote, an emoji of one code
/// point, an emoji with a skin tone (two code points), an `e` with a
/// combining accent (two code points) and ` <> `. That is 11 graphemes and
/// 16 UTF-16 code units, and `get_x` starts at byte 48.
const unicode_source =
  "pub fn get() -> String {\n  \"😀👍🏽e\u{0301}\" <> get_x()\n}\n"

const clean = "pub fn get_one() -> Int {\n  1\n}\n"
