//// The SARIF reporter, against the schema file of OASIS and against the
//// parts of a log that a reader of SARIF counts on: the column unit, the
//// URI of a path, the braces of a message and the version of the tool.

import dream_quality.{set_link}
import dream_quality/internal/cli
import dream_quality/standards.{type Standards, add_rule, create_standards}
import dream_test/matchers.{be_equal, be_true, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, group, it}
import fixtures/json_schema.{get_sarif_problems}
import fixtures/packages.{create_package_with}
import fixtures/rules.{line_rule, message_rule, span_rule}
import gleam/dynamic.{type Dynamic}
import gleam/dynamic/decode
import gleam/json
import gleam/list
import gleam/result
import gleam/string
import simplifile

/// Line 2 holds, before `get_x`, two spaces, a quote, an emoji of one code
/// point, an emoji with a skin tone (two code points), an `e` with a
/// combining accent (two code points) and ` <> `. That is 11 graphemes and
/// 16 UTF-16 code units, and `get_x` starts at byte 48.
const unicode_source =
  "pub fn get() -> String {\n  \"😀👍🏽e\u{0301}\" <> get_x()\n}\n"

const unicode_start = 48

const unicode_end = 53

const clean = "pub fn get_one() -> Int {\n  1\n}\n"

/// The smallest log that conforms, with one result at the given URI.
fn create_log_at(uri: String) -> String {
  "{\"version\":\"2.1.0\",\"runs\":[{\"tool\":{\"driver\":{\"name\":\"t\"}},"
  <> "\"results\":[{\"message\":{\"text\":\"m\"},\"locations\":[{\"physicalLocation\":"
  <> "{\"artifactLocation\":{\"uri\":\""
  <> uri
  <> "\"},\"region\":{\"startLine\":1}}}]}]}]}"
}

fn unicode_standards() -> Standards {
  create_standards()
  |> add_rule(span_rule(start: unicode_start, end: unicode_end))
}

fn run_sarif(arguments: List(String), standards: Standards) -> Dynamic {
  let outcome = cli.run_with(["--reporter=sarif", ..arguments], standards)
  outcome.output
  |> json.parse(decode.dynamic)
  |> result.unwrap(dynamic.string(outcome.output))
}

/// The first item of the list at a field.
fn get_first(value: Dynamic, field: String) -> Dynamic {
  value
  |> decode.run(decode.at([field], decode.list(decode.dynamic)))
  |> result.unwrap([])
  |> list.first
  |> result.unwrap(dynamic.nil())
}

fn get_first_result(log: Dynamic) -> Dynamic {
  log |> get_first("runs") |> get_first("results")
}

fn get_first_location(log: Dynamic) -> Dynamic {
  log |> get_first_result |> get_first("locations")
}

fn get_uri(log: Dynamic) -> String {
  log
  |> get_first_location
  |> decode.run(decode.at(
    ["physicalLocation", "artifactLocation", "uri"],
    decode.string,
  ))
  |> result.unwrap("")
}

fn get_start_column(log: Dynamic) -> Int {
  log
  |> get_first_location
  |> decode.run(decode.at(
    ["physicalLocation", "region", "startColumn"],
    decode.int,
  ))
  |> result.unwrap(0)
}

/// The JSON pointer of each problem.
fn get_pointers(problems: List(String)) -> List(String) {
  list.map(problems, get_pointer)
}

fn get_pointer(problem: String) -> String {
  problem
  |> string.split_once(": ")
  |> result.map(get_head)
  |> result.unwrap(problem)
}

fn get_head(parts: #(String, String)) -> String {
  parts.0
}

fn get_golden_problems() -> List(#(String, List(String))) {
  "test/golden"
  |> simplifile.read_directory
  |> result.unwrap([])
  |> list.filter(string.ends_with(_, ".sarif"))
  |> list.sort(string.compare)
  |> list.map(check_golden)
  |> list.filter(has_problems)
}

fn check_golden(name: String) -> #(String, List(String)) {
  case simplifile.read("test/golden/" <> name) {
    Ok(text) -> #(name, get_sarif_problems(text))
    Error(error) -> #(name, [simplifile.describe_error(error)])
  }
}

fn has_problems(entry: #(String, List(String))) -> Bool {
  entry.1 != []
}

fn get_package_version() -> String {
  let text = simplifile.read("gleam.toml") |> result.unwrap("")
  text
  |> string.split("\n")
  |> list.find(string.starts_with(_, "version = \""))
  |> result.unwrap("")
  |> string.replace("version = ", "")
  |> string.replace("\"", "")
}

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
          cli.run_with(["--reporter=sarif", root], unicode_standards())

        // Assert
        outcome.output
        |> get_sarif_problems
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
          let outcome = cli.run_with(["--reporter=sarif", root], standards)

          // Assert
          outcome.output
          |> get_sarif_problems
          |> should
          |> be_equal([])
          |> or_fail_with("Expected the link to conform to the schema")
        },
      ),
      it("finds no problem in any SARIF log in test/golden", fn() {
        // Act
        let problems = get_golden_problems()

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
        let problems = get_sarif_problems(log)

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
        let problems = get_sarif_problems(log)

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
          |> string.replace("\"startLine\":1", "\"startLine\":0")

        // Act
        let problems = get_sarif_problems(log)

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
        let problems = get_sarif_problems(log)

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
        let problems = get_sarif_problems(log)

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
        let problems = get_sarif_problems(log)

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
        let problems = get_sarif_problems("Exceptions: 1 in 1 file")

        // Assert
        problems
        |> list.length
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
        let log = run_sarif([root], unicode_standards())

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
        let outcome = cli.run_with([root], unicode_standards())

        // Assert
        outcome.output
        |> string.contains("/src/a.gleam:2:12: [Test.Span] span")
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
        let log = run_sarif([root], standards)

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
        let assert Ok(here) = simplifile.current_directory()
        let standards = create_standards() |> add_rule(message_rule("m"))

        // Act
        let uri = run_sarif([here <> "/" <> root], standards) |> get_uri

        // Assert
        {
          string.starts_with(uri, "file:///")
          && string.ends_with(uri, "/build/test-cli-sarif-absolute/src/a.gleam")
        }
        |> should
        |> be_true
        |> or_fail_with("Expected a file URI, got " <> uri)
      }),
      it("gives a file that is not Gleam a location with no region", fn() {
        // Arrange
        let standards = create_standards() |> add_rule(message_rule("m"))

        // Act
        let log = run_sarif(["fixtures/cli/notes.txt"], standards)

        // Assert
        log
        |> get_first("runs")
        |> get_first("invocations")
        |> get_first("toolExecutionNotifications")
        |> get_first("locations")
        |> should
        |> be_equal(
          json.parse(
            "{\"physicalLocation\":{\"artifactLocation\":{\"uri\":\"fixtures/cli/notes.txt\"}}}",
            decode.dynamic,
          )
          |> result.unwrap(dynamic.nil()),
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
        let log = run_sarif([root], standards)

        // Assert
        log
        |> get_first_result
        |> decode.run(decode.at(["message", "text"], decode.string))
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
        let log = run_sarif([root], standards)

        // Assert
        log
        |> get_first("runs")
        |> decode.run(decode.at(["results"], decode.list(decode.dynamic)))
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
        let log = run_sarif([root], standards)

        // Assert
        log
        |> get_first("runs")
        |> decode.run(decode.at(["tool", "driver", "version"], decode.string))
        |> should
        |> be_equal(Ok(get_package_version()))
        |> or_fail_with("Expected the version in gleam.toml")
      }),
    ]),
  ])
}
