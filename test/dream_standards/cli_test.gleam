//// The CLI edge: argument parsing, the exit code policy, the human and
//// JSON forms, the sort order, and the run that keeps going when one file
//// cannot be parsed.

import dream_standards/cli.{run}
import dream_test/matchers.{be_equal, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/types.{type AssertionResult, AssertionFailed, AssertionOk}
import dream_test/unit.{describe, it}
import gleam/string
import simplifile

const pool_human =
  "fixtures/cli/pool.gleam:1:1: [Naming.NoModulePrefix: error] the function name repeats the module segment pool\n"
  <> "fixtures/cli/pool.gleam:3:10: [Lint.NoNestedCase: error] case nested inside case, factor it into a helper\n"
  <> "2 offense(s)"

const broken_diagnostic =
  "fixtures/cli/broken.gleam: could not parse fixtures/cli/broken.gleam: UnexpectedToken(LeftBrace, Position(15))"

const nested_message = "case nested inside case, factor it into a helper"

const discard_message =
  "Error payload discarded while recovering: bind it or pass the reason up"

fn all(
  checks: List(Result(AssertionResult, String)),
) -> Result(AssertionResult, String) {
  case checks {
    [] -> Ok(AssertionOk)
    [first, ..rest] -> continue_all(first, rest)
  }
}

fn continue_all(
  first: Result(AssertionResult, String),
  rest: List(Result(AssertionResult, String)),
) -> Result(AssertionResult, String) {
  case first {
    Error(message) -> Error(message)
    // or_fail_with wraps a failed assertion in Ok, so the failure lives
    // inside the Ok: an AssertionFailed fails the test.
    Ok(AssertionFailed(failure)) -> Error(failure.message)
    Ok(_) -> all(rest)
  }
}

/// Creates a directory, tolerating one that already exists.
fn ensure_directory(path: String) -> Nil {
  case simplifile.create_directory(path) {
    Ok(Nil) -> Nil
    Error(simplifile.Eexist) -> Nil
    Error(cause) -> panic as { simplifile.describe_error(cause) }
  }
}

/// The process's current directory, from the Erlang file module: the tests
/// run from the repo root, so an absolute target can be built from it.
@external(erlang, "dream_standards_main", "get_cwd")
fn cwd() -> String

/// Creates a config fixture package under build/test-cli-<name> and returns
/// its root: a path list, a global exclude, NoErrorReasonDiscard off, and
/// NoModulePrefix a warning with its own exclude. Every test that needs a
/// package gets its own directory, so tests running in parallel never share
/// a config file.
fn make_config_package(name: String) -> String {
  let root = "build/test-cli-" <> name
  ensure_directory(root)
  let assert Ok(Nil) =
    simplifile.write(root <> "/gleam.toml", "name = \"test-cli\"\n")
  let assert Ok(Nil) =
    simplifile.write(
      root <> "/dream_standards.toml",
      "[standards]\n"
        <> "paths = [\"src\"]\n"
        <> "exclude = [\"**/whole_file.gleam\"]\n"
        <> "\n"
        <> "[standards.Lint.NoErrorReasonDiscard]\n"
        <> "severity = \"off\"\n"
        <> "\n"
        <> "[standards.Naming.NoModulePrefix]\n"
        <> "severity = \"warn\"\n"
        <> "exclude = [\"**/named/**\"]\n",
    )
  ensure_directory(root <> "/src")
  ensure_directory(root <> "/src/named")
  let assert Ok(Nil) =
    simplifile.write(
      root <> "/src/mixed.gleam",
      "pub fn mixed_open(result: Result(Int, String)) -> Int {\n"
        <> "  case result {\n"
        <> "    Error(_) -> 0\n"
        <> "    Ok(value) -> case value {\n"
        <> "      1 -> 1\n"
        <> "      _ -> 2\n"
        <> "    }\n"
        <> "  }\n"
        <> "}\n",
    )
  let assert Ok(Nil) =
    simplifile.write(
      root <> "/src/whole_file.gleam",
      "pub fn whole(x: Int) -> Int {\n"
        <> "  case x {\n"
        <> "    1 -> case x {\n"
        <> "      _ -> 2\n"
        <> "    }\n"
        <> "    _ -> 3\n"
        <> "  }\n"
        <> "}\n",
    )
  let assert Ok(Nil) =
    simplifile.write(
      root <> "/src/named/pool.gleam",
      "pub fn pool_open(x: Int) -> Int {\n"
        <> "  case x {\n"
        <> "    1 -> case x {\n"
        <> "      _ -> 2\n"
        <> "    }\n"
        <> "    _ -> 3\n"
        <> "  }\n"
        <> "}\n",
    )
  root
}

pub fn tests() -> TestSuite {
  describe("cli", [
    it("exits 0 and summarizes no offenses for a clean file", fn() {
      // Act
      let outcome = run(["fixtures/cli/clean.gleam"])

      // Assert
      all([
        outcome.exit_code
          |> should
          |> be_equal(0)
          |> or_fail_with("Expected a clean run to exit 0"),
        outcome.output
          |> should
          |> be_equal("0 offense(s)")
          |> or_fail_with("Expected the clean summary"),
      ])
    }),
    it("prints offenses as path:line:column with the rule and a summary", fn() {
      // Act
      let outcome = run(["fixtures/cli/pool.gleam"])

      // Assert
      all([
        outcome.exit_code
          |> should
          |> be_equal(1)
          |> or_fail_with("Expected offenses to exit 1"),
        outcome.output
          |> should
          |> be_equal(pool_human)
          |> or_fail_with(
            "Expected the human form, line by line, then the summary",
          ),
      ])
    }),
    it("sorts offenses by path, then line, then column, then rule", fn() {
      // Act
      let outcome =
        run([
          "--json",
          "fixtures/cli/pool.gleam",
          "fixtures/cli/sub/a.gleam",
          "fixtures/cli/sub/b.gleam",
        ])

      // Assert: pool first (two offenses, line 1 before line 3), then
      // sub/a, then sub/b.
      let expected =
        "{\"schema_version\":1,\"diagnostics\":[],\"offenses\":["
        <> "{\"path\":\"fixtures/cli/pool.gleam\",\"line\":1,\"column\":1,\"rule\":\"Naming.NoModulePrefix\",\"severity\":\"error\",\"message\":\"the function name repeats the module segment pool\"},"
        <> "{\"path\":\"fixtures/cli/pool.gleam\",\"line\":3,\"column\":10,\"rule\":\"Lint.NoNestedCase\",\"severity\":\"error\",\"message\":\""
        <> nested_message
        <> "\"},"
        <> "{\"path\":\"fixtures/cli/sub/a.gleam\",\"line\":3,\"column\":10,\"rule\":\"Lint.NoNestedCase\",\"severity\":\"error\",\"message\":\""
        <> nested_message
        <> "\"},"
        <> "{\"path\":\"fixtures/cli/sub/b.gleam\",\"line\":3,\"column\":5,\"rule\":\"Lint.NoErrorReasonDiscard\",\"severity\":\"error\",\"message\":\""
        <> discard_message
        <> "\"}]}"
      outcome.output
      |> should
      |> be_equal(expected)
      |> or_fail_with("Expected the sorted offenses in the JSON form")
    }),
    it("carries the schema version in the JSON output", fn() {
      // Act
      let outcome = run(["--json", "fixtures/cli/clean.gleam"])

      // Assert
      outcome.output
      |> should
      |> be_equal("{\"schema_version\":1,\"diagnostics\":[],\"offenses\":[]}")
      |> or_fail_with("Expected the schema version and empty lists")
    }),
    it("reports a parse failure as a diagnostic and keeps going", fn() {
      // Act
      let outcome =
        run(["fixtures/cli/broken.gleam", "fixtures/cli/pool.gleam"])

      // Assert: the diagnostic first, then the offenses of the file that
      // parsed, then both summaries.
      let expected =
        broken_diagnostic
        <> "\n"
        <> "fixtures/cli/pool.gleam:1:1: [Naming.NoModulePrefix: error] the function name repeats the module segment pool\n"
        <> "fixtures/cli/pool.gleam:3:10: [Lint.NoNestedCase: error] "
        <> nested_message
        <> "\n2 offense(s)\n1 diagnostic(s)"
      all([
        outcome.exit_code
          |> should
          |> be_equal(2)
          |> or_fail_with("Expected a parse failure to exit 2"),
        outcome.output
          |> should
          |> be_equal(expected)
          |> or_fail_with("Expected the diagnostic and the continued run"),
      ])
    }),
    it("walks a directory for Gleam files and skips the rest", fn() {
      // Act: fixtures/cli holds clean, pool, café, taste, broken, sub/,
      // a notes.txt, and a hidden file. The walk keeps the Gleam files.
      // The directory target is a package: it finds its own gleam.toml, so
      // the default config applies and the raw discards in same_line.gleam
      // and sub/b.gleam offend.
      let outcome = run(["fixtures/cli"])

      // Assert
      let expected =
        broken_diagnostic
        <> "\n"
        <> "fixtures/cli/café.gleam:3:12: [Lint.NoNestedCase: error] "
        <> nested_message
        <> "\n"
        <> "fixtures/cli/pool.gleam:1:1: [Naming.NoModulePrefix: error] the function name repeats the module segment pool\n"
        <> "fixtures/cli/pool.gleam:3:10: [Lint.NoNestedCase: error] "
        <> nested_message
        <> "\n"
        <> "fixtures/cli/same_line.gleam:2:30: [Lint.NoNestedCase: error] "
        <> nested_message
        <> "\n"
        <> "fixtures/cli/same_line.gleam:2:43: [Lint.NoErrorReasonDiscard: error] "
        <> discard_message
        <> "\n"
        <> "fixtures/cli/sub/a.gleam:3:10: [Lint.NoNestedCase: error] "
        <> nested_message
        <> "\n"
        <> "fixtures/cli/sub/b.gleam:3:5: [Lint.NoErrorReasonDiscard: error] "
        <> discard_message
        <> "\n"
        <> "fixtures/cli/taste.gleam:3:15: [Lint.NoNestedCase: error] "
        <> nested_message
        <> "\n"
        <> "fixtures/cli/twin.gleam:2:5: [nolint: error] stale nolint suppression, no Lint.NoErrorDiscard offense starts on line 2\n"
        <> "fixtures/cli/twin.gleam:2:5: [nolint: error] stale nolint suppression, no Lint.NoNestedCase offense starts on line 2\n"
        <> "10 offense(s)\n1 diagnostic(s)"
      all([
        outcome.exit_code
          |> should
          |> be_equal(2)
          |> or_fail_with("Expected the broken file to exit 2"),
        outcome.output
          |> should
          |> be_equal(expected)
          |> or_fail_with(
            "Expected the walked files in path order, with the grapheme column for the emoji clause",
          ),
      ])
    }),
    it("reports a missing path as a read diagnostic", fn() {
      // Act
      let outcome = run(["fixtures/cli/missing.gleam"])

      // Assert
      let expected =
        "fixtures/cli/missing.gleam: no such path: fixtures/cli/missing.gleam\n0 offense(s)\n1 diagnostic(s)"
      all([
        outcome.exit_code
          |> should
          |> be_equal(2)
          |> or_fail_with("Expected a missing path to exit 2"),
        outcome.output
          |> should
          |> be_equal(expected)
          |> or_fail_with("Expected the read diagnostic and the summary"),
      ])
    }),
    it("treats an unknown option as an error", fn() {
      // Act
      let outcome = run(["--nope"])

      // Assert
      all([
        outcome.exit_code
          |> should
          |> be_equal(2)
          |> or_fail_with("Expected an unknown option to exit 2"),
        outcome.output
          |> should
          |> be_equal("unknown option: --nope\n0 offense(s)\n1 diagnostic(s)")
          |> or_fail_with("Expected the unknown option to be named"),
      ])
    }),
    it("prints the usage with --help", fn() {
      // Act
      let outcome = run(["--help"])

      // Assert
      all([
        outcome.exit_code
          |> should
          |> be_equal(0)
          |> or_fail_with("Expected help to exit 0"),
        string.contains(
          outcome.output,
          "Usage: dream_standards [options] [paths...] [-- paths...]",
        )
          |> should
          |> be_equal(True)
          |> or_fail_with("Expected the usage line"),
        string.contains(outcome.output, "--json")
          |> should
          |> be_equal(True)
          |> or_fail_with("Expected the JSON flag in the usage"),
        string.contains(outcome.output, "warn_fails")
          |> should
          |> be_equal(True)
          |> or_fail_with("Expected warn_fails in the usage"),
      ])
    }),
    it("treats -h as a synonym for --help", fn() {
      // Act
      let outcome = run(["-h"])

      // Assert
      outcome.exit_code
      |> should
      |> be_equal(0)
      |> or_fail_with("Expected -h to print the usage")
    }),
    it("treats a single-dash argument as an option, not a path", fn() {
      // Act
      let outcome = run(["-x"])

      // Assert
      outcome.output
      |> should
      |> be_equal("unknown option: -x\n0 offense(s)\n1 diagnostic(s)")
      |> or_fail_with("Expected the single-dash option to be an error")
    }),
    it("renders an argument error as JSON when --json is present", fn() {
      // Act: the unknown option comes before --json, which is still the
      // command line's choice of form.
      let outcome = run(["-x", "--json"])

      // Assert
      outcome.output
      |> should
      |> be_equal(
        "{\"schema_version\":1,\"diagnostics\":[{\"path\":\"\",\"message\":\"unknown option: -x\"}],\"offenses\":[]}",
      )
      |> or_fail_with("Expected the argument error in JSON")
    }),
    it("renders a parse failure after --json as JSON", fn() {
      // Act: the path comes first, the form switch second.
      let outcome = run(["fixtures/cli/broken.gleam", "--json"])

      // Assert
      all([
        string.starts_with(
          outcome.output,
          "{\"schema_version\":1,\"diagnostics\":[{\"path\":\"fixtures/cli/broken.gleam\",\"message\":\"could not parse fixtures/cli/broken.gleam:",
        )
          |> should
          |> be_equal(True)
          |> or_fail_with("Expected the parse diagnostic in JSON"),
        string.ends_with(outcome.output, "\"}],\"offenses\":[]}")
          |> should
          |> be_equal(True)
          |> or_fail_with("Expected the empty offenses list"),
      ])
    }),
    it("lints an absolute file target", fn() {
      // Act: the target is absolute; the leading slash must survive the
      // canonical form.
      let outcome = run([cwd() <> "/fixtures/cli/clean.gleam"])

      // Assert
      all([
        outcome.exit_code
          |> should
          |> be_equal(0)
          |> or_fail_with("Expected the clean file to exit 0"),
        outcome.output
          |> should
          |> be_equal("0 offense(s)")
          |> or_fail_with("Expected the clean file to stay clean"),
      ])
    }),
    it("canonicalizes the root target and reports the missing package", fn() {
      // Act: the target is the filesystem root. The canonical form keeps
      // the leading slash, and discovery finds no package at or above it.
      let outcome = run(["/"])

      // Assert
      outcome.output
      |> should
      |> be_equal(
        "/: no gleam.toml found at or above /\n0 offense(s)\n1 diagnostic(s)",
      )
      |> or_fail_with("Expected the root target's no-package diagnostic")
    }),
    it("lints an absolute directory target", fn() {
      // Act
      let outcome = run([cwd() <> "/fixtures/cli"])

      // Assert: the offenses carry the absolute target's spelling, and the
      // run sees the same files the relative target does.
      all([
        outcome.exit_code
          |> should
          |> be_equal(2)
          |> or_fail_with("Expected the broken fixture to exit 2"),
        string.contains(
          outcome.output,
          cwd() <> "/fixtures/cli/pool.gleam:1:1:",
        )
          |> should
          |> be_equal(True)
          |> or_fail_with("Expected the absolute path in the offense"),
        string.ends_with(outcome.output, "\n10 offense(s)\n1 diagnostic(s)")
          |> should
          |> be_equal(True)
          |> or_fail_with("Expected the same run as the relative target"),
      ])
    }),
    it("sorts diagnostics by path like the offenses", fn() {
      // Act: the targets are given in the order that the sort must fix.
      let outcome = run(["fixtures/cli/notes.txt", "fixtures/cli/broken.gleam"])

      // Assert
      outcome.output
      |> should
      |> be_equal(
        "fixtures/cli/broken.gleam: could not parse fixtures/cli/broken.gleam: UnexpectedToken(LeftBrace, Position(15))\n"
        <> "fixtures/cli/notes.txt: not a Gleam file: fixtures/cli/notes.txt\n"
        <> "0 offense(s)\n2 diagnostic(s)",
      )
      |> or_fail_with("Expected the diagnostics sorted by path")
    }),
    it("keeps both diagnostics of a doubly-targeted locked directory", fn() {
      // Arrange: the locked directory is walked from its parent and
      // targeted itself, and each route reports it.
      let dir = "build/double-locked"
      let assert Ok(Nil) = simplifile.delete_all([dir])
      ensure_directory(dir)
      ensure_directory(dir <> "/sub")
      let assert Ok(Nil) =
        simplifile.write(dir <> "/sub/a.gleam", "pub fn a() -> Int {\n  1\n}\n")
      ensure_directory(dir <> "/sub/inner")
      let assert Ok(Nil) =
        simplifile.set_permissions_octal(dir <> "/sub/inner", 0o000)

      // Act
      let outcome = run([dir, dir <> "/sub"])

      // Assert: the walk from the parent and the walk of the target each
      // report the unreadable directory, and the diagnostics keep both.
      let assert Ok(Nil) =
        simplifile.set_permissions_octal(dir <> "/sub/inner", 0o755)
      let assert Ok(Nil) = simplifile.delete_all([dir])
      outcome.output
      |> should
      |> be_equal(
        "build/double-locked/sub/inner: could not read build/double-locked/sub/inner: Permission denied\n"
        <> "build/double-locked/sub/inner: could not read build/double-locked/sub/inner: Permission denied\n"
        <> "0 offense(s)\n2 diagnostic(s)",
      )
      |> or_fail_with("Expected both routes to report the locked directory")
    }),
    it("exits 0 for a warning-only run by default", fn() {
      // Arrange: a package whose only offense is a warning.
      let root = "build/test-cli-warnfails-off"
      let assert Ok(Nil) = simplifile.delete_all([root])
      ensure_directory(root)
      let assert Ok(Nil) =
        simplifile.write(root <> "/gleam.toml", "name = \"warnfails\"\n")
      let assert Ok(Nil) =
        simplifile.write(
          root <> "/dream_standards.toml",
          "[standards.Naming.NoModulePrefix]\nseverity = \"warn\"\n",
        )
      ensure_directory(root <> "/src")
      let assert Ok(Nil) =
        simplifile.write(
          root <> "/src/warn.gleam",
          "pub fn warn_open(x: Int) -> Int {\n  x\n}\n",
        )

      // Act
      let outcome = run([root <> "/src"])

      // Assert
      all([
        outcome.exit_code
          |> should
          |> be_equal(0)
          |> or_fail_with("Expected the warning-only run to exit 0"),
        outcome.output
          |> should
          |> be_equal(
            "build/test-cli-warnfails-off/src/warn.gleam:1:1: [Naming.NoModulePrefix: warn] the function name repeats the module segment warn\n1 offense(s)",
          )
          |> or_fail_with("Expected the warning in the output"),
      ])
    }),
    it("exits 1 for a warning-only run when warn_fails is on", fn() {
      // Arrange: the same package with warn_fails on.
      let root = "build/test-cli-warnfails-on"
      let assert Ok(Nil) = simplifile.delete_all([root])
      ensure_directory(root)
      let assert Ok(Nil) =
        simplifile.write(root <> "/gleam.toml", "name = \"warnfails\"\n")
      let assert Ok(Nil) =
        simplifile.write(
          root <> "/dream_standards.toml",
          "[standards]\nwarn_fails = true\n\n[standards.Naming.NoModulePrefix]\nseverity = \"warn\"\n",
        )
      ensure_directory(root <> "/src")
      let assert Ok(Nil) =
        simplifile.write(
          root <> "/src/warn.gleam",
          "pub fn warn_open(x: Int) -> Int {\n  x\n}\n",
        )

      // Act
      let outcome = run([root <> "/src"])

      // Assert
      outcome.exit_code
      |> should
      |> be_equal(1)
      |> or_fail_with("Expected warn_fails to make the warning fail the run")
    }),
    it("takes paths after the separator", fn() {
      // Act: everything after `--` is a path, even a flag-shaped one.
      let outcome = run(["--", "fixtures/cli/clean.gleam"])

      // Assert
      outcome.exit_code
      |> should
      |> be_equal(0)
      |> or_fail_with("Expected the path after the separator to lint")
    }),
    it("applies the configured severities", fn() {
      // Arrange
      let root = make_config_package("severities")

      // Act
      let outcome = run(["--json", root <> "/src/mixed.gleam"])

      // Assert: the module prefix is a warning, the error discard is off,
      // and the nested case is an error.
      let expected =
        "{\"schema_version\":1,\"diagnostics\":[],\"offenses\":["
        <> "{\"path\":\"build/test-cli-severities/src/mixed.gleam\",\"line\":1,\"column\":1,\"rule\":\"Naming.NoModulePrefix\",\"severity\":\"warn\",\"message\":\"the function name repeats the module segment mixed\"},"
        <> "{\"path\":\"build/test-cli-severities/src/mixed.gleam\",\"line\":4,\"column\":18,\"rule\":\"Lint.NoNestedCase\",\"severity\":\"error\",\"message\":\""
        <> nested_message
        <> "\"}]}"
      outcome.output
      |> should
      |> be_equal(expected)
      |> or_fail_with("Expected the config's severities in the offenses")
    }),
    it("applies a rule's exclude globs", fn() {
      // Arrange
      let root = make_config_package("exclude")

      // Act: the rule exclude covers src/named, so the module prefix of
      // pool_open does not fire; the nested case does.
      let outcome = run(["--json", root <> "/src/named/pool.gleam"])

      // Assert
      let expected =
        "{\"schema_version\":1,\"diagnostics\":[],\"offenses\":["
        <> "{\"path\":\"build/test-cli-exclude/src/named/pool.gleam\",\"line\":3,\"column\":10,\"rule\":\"Lint.NoNestedCase\",\"severity\":\"error\",\"message\":\""
        <> nested_message
        <> "\"}]}"
      outcome.output
      |> should
      |> be_equal(expected)
      |> or_fail_with("Expected the excluded rule to stay silent")
    }),
    it("applies the global exclude over a walked directory", fn() {
      // Arrange
      let root = make_config_package("walk")

      // Act: the walk covers three files; whole_file.gleam is excluded by
      // the global glob.
      let outcome = run([root <> "/src"])

      // Assert
      all([
        outcome.exit_code
          |> should
          |> be_equal(1)
          |> or_fail_with("Expected the offenses to exit 1"),
        outcome.output
          |> should
          |> be_equal(
            "build/test-cli-walk/src/mixed.gleam:1:1: [Naming.NoModulePrefix: warn] the function name repeats the module segment mixed\n"
            <> "build/test-cli-walk/src/mixed.gleam:4:18: [Lint.NoNestedCase: error] "
            <> nested_message
            <> "\n"
            <> "build/test-cli-walk/src/named/pool.gleam:3:10: [Lint.NoNestedCase: error] "
            <> nested_message
            <> "\n3 offense(s)",
          )
          |> or_fail_with("Expected the excluded file to stay out"),
      ])
    }),
    it("walks the repo root when the target is the current directory", fn() {
      // Act: the explicit "." target walks the whole repo under the repo's
      // config: the corpus and the root fixtures offend, the test fixtures
      // are excluded, and the off discard rule stays silent.
      let outcome = run(["."])

      // Assert
      all([
        outcome.exit_code
          |> should
          |> be_equal(2)
          |> or_fail_with("Expected the broken fixtures to exit 2"),
        string.contains(
          outcome.output,
          "corpus/snippets/contributing_testing_standards.gleam:75:7: [Lint.NoNestedCase: error]",
        )
          |> should
          |> be_equal(True)
          |> or_fail_with("Expected the corpus to be walked"),
        string.contains(
          outcome.output,
          "fixtures/good.gleam:3:10: [Lint.NoNestedCase: error]",
        )
          |> should
          |> be_equal(True)
          |> or_fail_with("Expected the root fixtures to be walked"),
        string.contains(outcome.output, "test/fixtures/")
          |> should
          |> be_equal(False)
          |> or_fail_with("Expected the config's exclude to hold"),
        string.contains(outcome.output, "NoErrorReasonDiscard")
          |> should
          |> be_equal(False)
          |> or_fail_with("Expected the off discard rule to stay silent"),
      ])
    }),
    it(
      "honors the configured paths, excludes, and severities with no paths",
      fn() {
        // Act
        let outcome = run([])

        // Assert: the no-argument run discovers the package from the current
        // directory and loads its config. The config's paths are src and
        // test, so the root fixtures and the corpus are not walked: a root
        // walk would report their deliberate offenses. The exclude keeps
        // test/fixtures out, and the config's off severity keeps the raw
        // discard in discard_probe.gleam silent: with the rule on, the run
        // would exit 1.
        all([
          outcome.exit_code
            |> should
            |> be_equal(0)
            |> or_fail_with("Expected the configured run to be clean"),
          outcome.output
            |> should
            |> be_equal("0 offense(s)")
            |> or_fail_with("Expected only the configured paths to be walked"),
        ])
      },
    ),
    it("carries the path and message in JSON diagnostics", fn() {
      // Act
      let outcome = run(["--json", "fixtures/cli/broken.gleam"])

      // Assert: the message detail is glance's, so pin the shape around
      // it instead of the whole string.
      all([
        string.starts_with(
          outcome.output,
          "{\"schema_version\":1,\"diagnostics\":[{\"path\":\"fixtures/cli/broken.gleam\",\"message\":\"could not parse fixtures/cli/broken.gleam:",
        )
          |> should
          |> be_equal(True)
          |> or_fail_with("Expected the diagnostic with its path"),
        string.ends_with(outcome.output, "\"}],\"offenses\":[]}")
          |> should
          |> be_equal(True)
          |> or_fail_with("Expected the empty offenses list"),
      ])
    }),
    it("reports a target behind a non-directory as a diagnostic", fn() {
      // Arrange: a plain file stands where a directory should be, so the
      // manifest stat fails with not-a-directory.
      let file = "build/notdir"
      let assert Ok(Nil) = simplifile.delete_all([file])
      let assert Ok(Nil) = simplifile.write(file, "plain\n")

      // Act
      let outcome = run([file <> "/x.gleam"])

      // Assert
      let assert Ok(Nil) = simplifile.delete_all([file])
      let expected =
        "build/notdir/gleam.toml: could not read build/notdir/gleam.toml: "
        <> "Enotdir\n0 offense(s)\n1 diagnostic(s)"
      outcome.output
      |> should
      |> be_equal(expected)
      |> or_fail_with("Expected the not-a-directory diagnostic")
    }),
    it("compares offenses that share path, line, and column", fn() {
      // Act: the two stale suppressions sit at the same byte, so their
      // offenses share path, line, and column, and the sort falls through
      // to the rule.
      let outcome = run(["fixtures/cli/twin.gleam"])

      // Assert
      all([
        outcome.exit_code
          |> should
          |> be_equal(1)
          |> or_fail_with("Expected the stale suppressions to exit 1"),
        outcome.output
          |> should
          |> be_equal(
            "fixtures/cli/twin.gleam:2:5: [nolint: error] stale nolint suppression, no Lint.NoErrorDiscard offense starts on line 2\n"
            <> "fixtures/cli/twin.gleam:2:5: [nolint: error] stale nolint suppression, no Lint.NoNestedCase offense starts on line 2\n"
            <> "2 offense(s)",
          )
          |> or_fail_with("Expected both stale suppressions at the same spot"),
      ])
    }),
    it("reports a config error and exits 2", fn() {
      // Arrange: a package whose config names a key the strict validator
      // does not know.
      ensure_directory("build/test-cli-bad")
      let assert Ok(Nil) =
        simplifile.write("build/test-cli-bad/gleam.toml", "name = \"bad\"\n")
      let assert Ok(Nil) =
        simplifile.write(
          "build/test-cli-bad/dream_standards.toml",
          "[standards]\nnope = true\n",
        )

      // Act
      let outcome = run(["build/test-cli-bad/src/anything.gleam"])

      // Assert
      all([
        outcome.exit_code
          |> should
          |> be_equal(2)
          |> or_fail_with("Expected a config error to exit 2"),
        outcome.output
          |> should
          |> be_equal(
            "config key nope must be table\n0 offense(s)\n1 diagnostic(s)",
          )
          |> or_fail_with("Expected the unknown key to be named"),
      ])
    }),
    it("reports a target it cannot stat as a diagnostic", fn() {
      // Arrange: a locked directory the target sits behind. Discovery stats
      // the package manifest inside the target's directory first, so the
      // stat failure surfaces there.
      let locked = "build/locked-target"
      let assert Ok(Nil) = simplifile.delete_all([locked])
      ensure_directory(locked)
      let assert Ok(Nil) = simplifile.set_permissions_octal(locked, 0o000)

      // Act
      let outcome = run([locked <> "/x.gleam"])

      // Assert
      let assert Ok(Nil) = simplifile.set_permissions_octal(locked, 0o755)
      let assert Ok(Nil) = simplifile.delete_all([locked])
      outcome.exit_code
      |> should
      |> be_equal(2)
      |> or_fail_with("Expected an unreadable target to exit 2")
    }),
    it("pins the stat-failure diagnostic of an unreadable target", fn() {
      // Arrange
      let locked = "build/locked-stat"
      let assert Ok(Nil) = simplifile.delete_all([locked])
      ensure_directory(locked)
      let assert Ok(Nil) = simplifile.set_permissions_octal(locked, 0o000)

      // Act
      let outcome = run([locked <> "/x.gleam"])

      // Assert: discovery stats the package manifest inside the locked
      // directory, and the stat failure is the diagnostic.
      let assert Ok(Nil) = simplifile.set_permissions_octal(locked, 0o755)
      let assert Ok(Nil) = simplifile.delete_all([locked])
      outcome.output
      |> should
      |> be_equal(
        "build/locked-stat/gleam.toml: could not read "
        <> "build/locked-stat/gleam.toml: Eacces\n"
        <> "0 offense(s)\n1 diagnostic(s)",
      )
      |> or_fail_with("Expected the manifest stat failure as the diagnostic")
    }),
    it("reports a target whose name is too long as a diagnostic", fn() {
      // Arrange: a component past the filesystem's name limit makes the
      // target's own stat fail with too-long-name, while the ancestor
      // stats for discovery stay short and succeed.
      let target = "build/long/" <> string.repeat("a", 300)
      let assert Ok(Nil) = simplifile.delete_all(["build/long"])
      ensure_directory("build/long")

      // Act
      let outcome = run([target])

      // Assert
      let assert Ok(Nil) = simplifile.delete_all(["build/long"])
      outcome.output
      |> should
      |> be_equal(
        target
        <> ": could not read "
        <> target
        <> ": File name too long\n0 offense(s)\n1 diagnostic(s)",
      )
      |> or_fail_with("Expected the too-long name as the diagnostic")
    }),
    it("reports a locked target's unreadable walk as a diagnostic", fn() {
      // Arrange
      let locked = "build/locked-walk"
      let assert Ok(Nil) = simplifile.delete_all([locked])
      ensure_directory(locked)
      let assert Ok(Nil) = simplifile.set_permissions_octal(locked, 0o000)

      // Act
      let outcome = run([locked])

      // Assert: the target is a directory, so discovery checks it first;
      // the locked directory makes its manifest stat fail, and the failure
      // is the diagnostic, not an empty walk.
      let assert Ok(Nil) = simplifile.set_permissions_octal(locked, 0o755)
      let assert Ok(Nil) = simplifile.delete_all([locked])
      outcome.output
      |> should
      |> be_equal(
        "build/locked-walk/gleam.toml: could not read "
        <> "build/locked-walk/gleam.toml: Eacces\n"
        <> "0 offense(s)\n1 diagnostic(s)",
      )
      |> or_fail_with("Expected the locked manifest as the diagnostic")
    }),
    it("diagnoses the entries whose stat fails inside a walked directory", fn() {
      // Arrange: a tree of its own under build/, so the no-argument walk
      // never meets its locked entries. The manifest sits in the tree's
      // parent, the directory discovery reaches for a target, so the tree
      // resolves to the default config and both rules run. A locked
      // directory and a symlink into it: the directory cannot be read, the
      // symlink's stat follows into it and fails. The files beside them
      // still offend.
      let dir = "build/locked-tree/inner-tree"
      let assert Ok(Nil) = simplifile.delete_all(["build/locked-tree"])
      ensure_directory("build/locked-tree")
      let assert Ok(Nil) =
        simplifile.write(
          "build/locked-tree/gleam.toml",
          "name = \"locked_tree\"\n",
        )
      ensure_directory(dir)
      let assert Ok(Nil) =
        simplifile.write(
          dir <> "/a.gleam",
          "pub fn sub_a(x: Int) -> Int {\n  case x {\n    1 -> case x {\n      _ -> 2\n    }\n    _ -> 3\n  }\n}\n",
        )
      let assert Ok(Nil) =
        simplifile.write(
          dir <> "/b.gleam",
          "pub fn sub_b(result: Result(Int, String)) -> Int {\n  case result {\n    Error(_) -> 0\n    Ok(value) -> value\n  }\n}\n",
        )
      ensure_directory(dir <> "/locked")
      let assert Ok(Nil) =
        simplifile.write(
          dir <> "/locked/inner.gleam",
          "pub fn inner() -> Int {\n  1\n}\n",
        )
      let assert Ok(Nil) =
        simplifile.create_symlink(
          to: "locked/inner.gleam",
          from: dir <> "/deeplink.gleam",
        )
      let assert Ok(Nil) =
        simplifile.set_permissions_octal(dir <> "/locked", 0o000)

      // Act
      let outcome = run([dir])

      // Assert: both broken entries are diagnostics naming their paths,
      // sorted by path; the files beside them still offend, one per rule.
      let assert Ok(Nil) =
        simplifile.set_permissions_octal(dir <> "/locked", 0o755)
      let assert Ok(Nil) = simplifile.delete_all(["build/locked-tree"])
      outcome.output
      |> should
      |> be_equal(
        "build/locked-tree/inner-tree/deeplink.gleam: could not read "
        <> "build/locked-tree/inner-tree/deeplink.gleam: Permission denied\n"
        <> "build/locked-tree/inner-tree/locked: could not read "
        <> "build/locked-tree/inner-tree/locked: Permission denied\n"
        <> "build/locked-tree/inner-tree/a.gleam:3:10: [Lint.NoNestedCase: error] "
        <> nested_message
        <> "\n"
        <> "build/locked-tree/inner-tree/b.gleam:3:5: [Lint.NoErrorReasonDiscard: error] "
        <> discard_message
        <> "\n2 offense(s)\n2 diagnostic(s)",
      )
      |> or_fail_with(
        "Expected the broken entries as diagnostics and the files as offenses",
      )
    }),
    it("reports an explicit non-Gleam file target as a diagnostic", fn() {
      // Act: the target is a file, and the tool lints Gleam source only.
      let outcome = run(["fixtures/cli/notes.txt"])

      // Assert
      outcome.output
      |> should
      |> be_equal(
        "fixtures/cli/notes.txt: not a Gleam file: fixtures/cli/notes.txt\n"
        <> "0 offense(s)\n1 diagnostic(s)",
      )
      |> or_fail_with("Expected the not-a-Gleam-file diagnostic")
    }),
    it("walks an artifact-named directory outside a package root", fn() {
      // Arrange: a readable but not traversable directory: reading it works,
      // statting anything inside it fails. Its gen/ entry is checked against
      // the package-root rule, the stat fails, and the entry is treated as
      // source like any other — which then fails its own stat, a diagnostic.
      let dir = "build/pkgmix"
      let assert Ok(Nil) = simplifile.delete_all([dir])
      ensure_directory(dir)
      let assert Ok(Nil) =
        simplifile.write(dir <> "/gleam.toml", "name = \"pkgmix\"\n")
      ensure_directory(dir <> "/locked444")
      ensure_directory(dir <> "/locked444/gen")
      let assert Ok(Nil) =
        simplifile.write(
          dir <> "/locked444/gen/y.gleam",
          "pub fn y(x: Int) -> Int {\n  case x {\n    1 -> case x {\n      _ -> 2\n    }\n    _ -> 3\n  }\n}\n",
        )
      let assert Ok(Nil) =
        simplifile.set_permissions_octal(dir <> "/locked444", 0o444)

      // Act
      let outcome = run([dir])

      // Assert
      let assert Ok(Nil) =
        simplifile.set_permissions_octal(dir <> "/locked444", 0o755)
      let assert Ok(Nil) = simplifile.delete_all([dir])
      outcome.output
      |> should
      |> be_equal(
        "build/pkgmix/locked444/gen: could not read "
        <> "build/pkgmix/locked444/gen: Permission denied\n"
        <> "0 offense(s)\n1 diagnostic(s)",
      )
      |> or_fail_with("Expected the stat failure inside the locked directory")
    }),
    it("skips a symlink cycle instead of following it forever", fn() {
      // Arrange: a directory whose symlink points back at itself. The walk
      // records each directory's fingerprint and skips a directory it has
      // already walked.
      let dir = "build/cycle"
      let assert Ok(Nil) = simplifile.delete_all([dir])
      ensure_directory(dir)
      ensure_directory(dir <> "/dir")
      let assert Ok(Nil) =
        simplifile.write(
          dir <> "/dir/a.gleam",
          "pub fn a(x: Int) -> Int {\n  case x {\n    1 -> case x {\n      _ -> 2\n    }\n    _ -> 3\n  }\n}\n",
        )
      let assert Ok(Nil) =
        simplifile.create_symlink(to: "..", from: dir <> "/dir/loop")

      // Act
      let outcome = run([dir])

      // Assert: the file offends once; the cycle contributes nothing.
      let assert Ok(Nil) = simplifile.delete_all([dir])
      outcome.output
      |> should
      |> be_equal(
        "build/cycle/dir/a.gleam:3:10: [Lint.NoNestedCase: error] "
        <> nested_message
        <> "\n1 offense(s)",
      )
      |> or_fail_with("Expected the cycle to be skipped without looping")
    }),
    it(
      "walks a parent target with the package root stripped from snapshots",
      fn() {
        // Act: the target walks up one directory. Discovery finds the package
        // at fixtures/cli among the target's ancestors, the files keep the
        // target's spelling in the output, and the snapshot paths are
        // root-relative.
        let outcome = run(["fixtures/cli/.."])

        // Assert
        let expected =
          "fixtures/cli/../bad.gleam: could not parse "
          <> "fixtures/cli/../bad.gleam: UnexpectedToken(Let, Position(0))\n"
          <> "fixtures/cli/../cli/broken.gleam: could not parse "
          <> "fixtures/cli/../cli/broken.gleam: "
          <> "UnexpectedToken(LeftBrace, Position(15))\n"
          <> "fixtures/cli/../cli/café.gleam:3:12: [Lint.NoNestedCase: error] "
          <> nested_message
          <> "\n"
          <> "fixtures/cli/../cli/pool.gleam:1:1: [Naming.NoModulePrefix: error] the function name repeats the module segment pool\n"
          <> "fixtures/cli/../cli/pool.gleam:3:10: [Lint.NoNestedCase: error] "
          <> nested_message
          <> "\n"
          <> "fixtures/cli/../cli/same_line.gleam:2:30: [Lint.NoNestedCase: error] "
          <> nested_message
          <> "\n"
          <> "fixtures/cli/../cli/same_line.gleam:2:43: [Lint.NoErrorReasonDiscard: error] "
          <> discard_message
          <> "\n"
          <> "fixtures/cli/../cli/sub/a.gleam:3:10: [Lint.NoNestedCase: error] "
          <> nested_message
          <> "\n"
          <> "fixtures/cli/../cli/sub/b.gleam:3:5: [Lint.NoErrorReasonDiscard: error] "
          <> discard_message
          <> "\n"
          <> "fixtures/cli/../cli/taste.gleam:3:15: [Lint.NoNestedCase: error] "
          <> nested_message
          <> "\n"
          <> "fixtures/cli/../cli/twin.gleam:2:5: [nolint: error] stale nolint suppression, no Lint.NoErrorDiscard offense starts on line 2\n"
          <> "fixtures/cli/../cli/twin.gleam:2:5: [nolint: error] stale nolint suppression, no Lint.NoNestedCase offense starts on line 2\n"
          <> "fixtures/cli/../good.gleam:3:10: [Lint.NoNestedCase: error] "
          <> nested_message
          <> "\n11 offense(s)\n2 diagnostic(s)"
        outcome.output
        |> should
        |> be_equal(expected)
        |> or_fail_with("Expected the parent walk with root-relative snapshots")
      },
    ),
    it("compares offenses that share path and line but differ in column", fn() {
      // Act: the nested case and the error discard sit on the same line at
      // different columns, so the sort reaches the column comparison.
      let outcome = run(["fixtures/cli/same_line.gleam"])

      // Assert
      all([
        outcome.exit_code
          |> should
          |> be_equal(1)
          |> or_fail_with("Expected the two offenses to exit 1"),
        outcome.output
          |> should
          |> be_equal(
            "fixtures/cli/same_line.gleam:2:30: [Lint.NoNestedCase: error] case nested inside case, factor it into a helper\n"
            <> "fixtures/cli/same_line.gleam:2:43: [Lint.NoErrorReasonDiscard: error] Error payload discarded while recovering: bind it or pass the reason up\n"
            <> "2 offense(s)",
          )
          |> or_fail_with("Expected the offenses ordered by column"),
      ])
    }),
    it("reports a target whose stat follows into a locked directory", fn() {
      // Arrange: a symlink stands where the target is given; the symlink
      // exists, but following it into the locked directory fails.
      let locked = "build/locked-expand"
      let link = "build/expand-target"
      let assert Ok(Nil) = simplifile.delete_all([locked, link])
      ensure_directory(locked)
      let assert Ok(Nil) =
        simplifile.write(
          locked <> "/inner.gleam",
          "pub fn inner() -> Int {\n  1\n}\n",
        )
      let assert Ok(Nil) =
        simplifile.create_symlink(to: "locked-expand/inner.gleam", from: link)
      let assert Ok(Nil) = simplifile.set_permissions_octal(locked, 0o000)

      // Act
      let outcome = run([link])

      // Assert
      let assert Ok(Nil) = simplifile.set_permissions_octal(locked, 0o755)
      let assert Ok(Nil) = simplifile.delete_all([link, locked])
      all([
        outcome.exit_code
          |> should
          |> be_equal(2)
          |> or_fail_with("Expected the locked target to exit 2"),
        string.contains(outcome.output, "could not read build/expand-target")
          |> should
          |> be_equal(True)
          |> or_fail_with(
            "Expected the followed stat failure to be a diagnostic",
          ),
      ])
    }),
  ])
}
