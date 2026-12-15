//// The golden outputs the CLI suite pins whole-value: the human form, the
//// JSON form, and the diagnostics, exactly as the tool produced them.

import dream_errors.{Failed, Unavailable}
import dream_standards.{
  type LintReport, FileUnreadable, LintReport, SourceUnparseable,
}
import dream_standards/severity
import glance
import simplifile

/// The offense message the nested case rule always carries.
pub const nested_message = "case nested inside case, factor it into a helper"

/// The offense message the reason-discard rule always carries.
pub const discard_message =
  "Error payload discarded while recovering: bind it or pass the reason up"

/// The offense message the Nil-body discard rule always carries.
pub const nil_discard_message =
  "Error payload discarded into a Nil body, the failure is swallowed: bind the reason or return it"

/// The human form of the pool fixture's two offenses.
pub const pool_human =
  "fixtures/cli/pool.gleam:1:1: [Naming.NoModulePrefix: error] the function name repeats the module segment pool\n"
  <> "fixtures/cli/pool.gleam:3:10: [Lint.NoNestedCase: error] case nested inside case, factor it into a helper\n"
  <> "2 offense(s)"

/// The parse diagnostic of the broken CLI fixture.
pub const broken_diagnostic =
  "fixtures/cli/broken.gleam: could not parse fixtures/cli/broken.gleam: UnexpectedToken(LeftBrace, Position(15))"

/// The run of the broken and pool fixtures: the diagnostic first, then the
/// offenses of the file that parsed, then both summaries.
pub const parse_and_continue =
  broken_diagnostic
  <> "\n"
  <> "fixtures/cli/pool.gleam:1:1: [Naming.NoModulePrefix: error] the function name repeats the module segment pool\n"
  <> "fixtures/cli/pool.gleam:3:10: [Lint.NoNestedCase: error] "
  <> nested_message
  <> "\n2 offense(s)\n1 diagnostic(s)"

/// The walk of fixtures/cli: the walked files in path order, with the
/// grapheme column for the emoji clause.
pub const cli_walk =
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

/// The sorted offenses of the three fixtures in the JSON form: pool first
/// (two offenses, line 1 before line 3), then sub/a, then sub/b.
pub const json_sorted_offenses =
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

/// The JSON of a clean run: the schema version and the empty lists.
pub const json_clean =
  "{\"schema_version\":1,\"diagnostics\":[],\"offenses\":[]}"

/// The JSON of an unknown option before --json: the argument error in the
/// command line's chosen form.
pub const json_arg_error =
  "{\"schema_version\":1,\"diagnostics\":[{\"path\":\"\",\"message\":\"unknown option: -x\"}],\"offenses\":[]}"

/// The prefix of the JSON parse diagnostic: the shape around glance's own
/// detail, which is pinned separately.
pub const json_parse_prefix =
  "{\"schema_version\":1,\"diagnostics\":[{\"path\":\"fixtures/cli/broken.gleam\",\"message\":\"could not parse fixtures/cli/broken.gleam:"

/// The suffix of the JSON form with no offenses.
pub const json_parse_suffix = "\"}],\"offenses\":[]}"

/// The diagnostics sorted by path: the broken parse before the non-Gleam
/// file, however the targets were given.
pub const diagnostics_sorted =
  broken_diagnostic
  <> "\n"
  <> "fixtures/cli/notes.txt: not a Gleam file: fixtures/cli/notes.txt\n"
  <> "0 offense(s)\n2 diagnostic(s)"

/// The doubly-targeted locked directory: the walk from the parent and the
/// walk of the target each report the unreadable directory.
pub const double_locked =
  "build/double-locked/sub/inner: could not read build/double-locked/sub/inner: Permission denied\n"
  <> "build/double-locked/sub/inner: could not read build/double-locked/sub/inner: Permission denied\n"
  <> "0 offense(s)\n2 diagnostic(s)"

/// The warning-only run with warn_fails off: the warning in the human form,
/// exit 0. The package directory names the run.
pub fn warn_only_off(name: String) -> String {
  "build/test-cli-warnfails-"
  <> name
  <> "/src/warn.gleam:1:1: [Naming.NoModulePrefix: warn] the function name repeats the module segment warn\n1 offense(s)"
}

/// The configured severities in the JSON form: the module prefix is a
/// warning, the error discard is off, and the nested case is an error.
pub const json_severities =
  "{\"schema_version\":1,\"diagnostics\":[],\"offenses\":["
  <> "{\"path\":\"build/test-cli-severities/src/mixed.gleam\",\"line\":1,\"column\":1,\"rule\":\"Naming.NoModulePrefix\",\"severity\":\"warn\",\"message\":\"the function name repeats the module segment mixed\"},"
  <> "{\"path\":\"build/test-cli-severities/src/mixed.gleam\",\"line\":4,\"column\":18,\"rule\":\"Lint.NoNestedCase\",\"severity\":\"error\",\"message\":\""
  <> nested_message
  <> "\"}]}"

/// The rule exclude at work: the excluded rule stays silent, the nested case
/// does not.
pub const json_rule_exclude =
  "{\"schema_version\":1,\"diagnostics\":[],\"offenses\":["
  <> "{\"path\":\"build/test-cli-exclude/src/named/pool.gleam\",\"line\":3,\"column\":10,\"rule\":\"Lint.NoNestedCase\",\"severity\":\"error\",\"message\":\""
  <> nested_message
  <> "\"}]}"

/// The walk of the kitchen-sink package's src: the global exclude keeps
/// whole_file.gleam out. The package directory names the walk.
pub fn config_package_walk(name: String) -> String {
  let root = "build/test-cli-" <> name
  root
  <> "/src/mixed.gleam:1:1: [Naming.NoModulePrefix: warn] the function name repeats the module segment mixed\n"
  <> root
  <> "/src/mixed.gleam:4:18: [Lint.NoNestedCase: error] "
  <> nested_message
  <> "\n"
  <> root
  <> "/src/named/pool.gleam:3:10: [Lint.NoNestedCase: error] "
  <> nested_message
  <> "\n3 offense(s)"
}

/// The repo-root walk under the repo's config: the corpus and the root
/// fixtures offend, the test fixtures are excluded, and the off discard rule
/// stays silent.
pub const repo_walk =
  "fixtures/bad.gleam: could not parse fixtures/bad.gleam: UnexpectedToken(Let, Position(0))\n"
  <> "fixtures/cli/broken.gleam: could not parse fixtures/cli/broken.gleam: UnexpectedToken(LeftBrace, Position(15))\n"
  <> "corpus/snippets/contributing_testing_standards.gleam:75:7: [Lint.NoNestedCase: error] case nested inside case, factor it into a helper\n"
  <> "fixtures/cli/café.gleam:3:12: [Lint.NoNestedCase: error] case nested inside case, factor it into a helper\n"
  <> "fixtures/cli/pool.gleam:1:1: [Naming.NoModulePrefix: error] the function name repeats the module segment pool\n"
  <> "fixtures/cli/pool.gleam:3:10: [Lint.NoNestedCase: error] case nested inside case, factor it into a helper\n"
  <> "fixtures/cli/same_line.gleam:2:30: [Lint.NoNestedCase: error] case nested inside case, factor it into a helper\n"
  <> "fixtures/cli/sub/a.gleam:3:10: [Lint.NoNestedCase: error] case nested inside case, factor it into a helper\n"
  <> "fixtures/cli/taste.gleam:3:15: [Lint.NoNestedCase: error] case nested inside case, factor it into a helper\n"
  <> "fixtures/cli/twin.gleam:2:5: [nolint: error] stale nolint suppression, no Lint.NoErrorDiscard offense starts on line 2\n"
  <> "fixtures/cli/twin.gleam:2:5: [nolint: error] stale nolint suppression, no Lint.NoNestedCase offense starts on line 2\n"
  <> "fixtures/good.gleam:3:10: [Lint.NoNestedCase: error] case nested inside case, factor it into a helper\n"
  <> "10 offense(s)\n2 diagnostic(s)"

/// The no-argument run: only the configured paths are walked, and they are
/// clean.
pub const configured_run_clean = "0 offense(s)"

/// The missing path as a read diagnostic.
pub const missing_path =
  "fixtures/cli/missing.gleam: no such path: fixtures/cli/missing.gleam\n0 offense(s)\n1 diagnostic(s)"

/// The unknown option, named.
pub const unknown_option =
  "unknown option: --nope\n0 offense(s)\n1 diagnostic(s)"

/// The single-dash argument as an option error.
pub const single_dash_option =
  "unknown option: -x\n0 offense(s)\n1 diagnostic(s)"

/// The root target: the canonical form keeps the leading slash, and discovery
/// finds no package at or above it.
pub const root_target =
  "/: no gleam.toml found at or above /\n0 offense(s)\n1 diagnostic(s)"

/// The explicit non-Gleam file target as a diagnostic.
pub const non_gleam_file =
  "fixtures/cli/notes.txt: not a Gleam file: fixtures/cli/notes.txt\n0 offense(s)\n1 diagnostic(s)"

/// The two stale suppressions of the twin fixture, at the same spot: the
/// sort falls through to the rule.
pub const twin_stale =
  "fixtures/cli/twin.gleam:2:5: [nolint: error] stale nolint suppression, no Lint.NoErrorDiscard offense starts on line 2\n"
  <> "fixtures/cli/twin.gleam:2:5: [nolint: error] stale nolint suppression, no Lint.NoNestedCase offense starts on line 2\n"
  <> "2 offense(s)"

/// The same_line fixture's two offenses: the nested case and the error
/// discard on one line, ordered by column.
pub const same_line_pair =
  "fixtures/cli/same_line.gleam:2:30: [Lint.NoNestedCase: error] case nested inside case, factor it into a helper\n"
  <> "fixtures/cli/same_line.gleam:2:43: [Lint.NoErrorReasonDiscard: error] Error payload discarded while recovering: bind it or pass the reason up\n"
  <> "2 offense(s)"

/// The unknown config key, named.
pub const bad_config =
  "config key nope must be table\n0 offense(s)\n1 diagnostic(s)"

/// The not-a-directory diagnostic: a plain file stands where a directory
/// should be.
pub const not_a_directory =
  "build/notdir/gleam.toml: could not read build/notdir/gleam.toml: Enotdir\n0 offense(s)\n1 diagnostic(s)"

/// The locked target's manifest stat failure, for the locked directory name.
pub fn locked_manifest(name: String) -> String {
  "build/"
  <> name
  <> "/gleam.toml: could not read "
  <> "build/"
  <> name
  <> "/gleam.toml: Eacces\n"
  <> "0 offense(s)\n1 diagnostic(s)"
}

/// The locked tree: the broken entries as diagnostics sorted by path, and
/// the files beside them as offenses, one per rule.
pub const locked_tree =
  "build/locked-tree/inner-tree/deeplink.gleam: could not read build/locked-tree/inner-tree/deeplink.gleam: Permission denied\n"
  <> "build/locked-tree/inner-tree/locked: could not read build/locked-tree/inner-tree/locked: Permission denied\n"
  <> "build/locked-tree/inner-tree/a.gleam:3:10: [Lint.NoNestedCase: error] case nested inside case, factor it into a helper\n"
  <> "build/locked-tree/inner-tree/b.gleam:3:5: [Lint.NoErrorReasonDiscard: error] Error payload discarded while recovering: bind it or pass the reason up\n"
  <> "2 offense(s)\n2 diagnostic(s)"

/// The stat failure inside the locked directory: the gen/ entry is treated
/// as source, and its own stat fails.
pub const pkgmix_stat_failure =
  "build/pkgmix/locked444/gen: could not read build/pkgmix/locked444/gen: Permission denied\n0 offense(s)\n1 diagnostic(s)"

/// The symlink cycle: the file offends once, the cycle contributes nothing.
pub const cycle_skipped =
  "build/cycle/dir/a.gleam:3:10: [Lint.NoNestedCase: error] case nested inside case, factor it into a helper\n1 offense(s)"

/// The parent walk with the package root stripped from snapshots: the files
/// keep the target's spelling, and the snapshot paths are root-relative.
pub const parent_walk =
  "fixtures/cli/../bad.gleam: could not parse fixtures/cli/../bad.gleam: UnexpectedToken(Let, Position(0))\n"
  <> "fixtures/cli/../cli/broken.gleam: could not parse fixtures/cli/../cli/broken.gleam: UnexpectedToken(LeftBrace, Position(15))\n"
  <> "fixtures/cli/../cli/café.gleam:3:12: [Lint.NoNestedCase: error] case nested inside case, factor it into a helper\n"
  <> "fixtures/cli/../cli/pool.gleam:1:1: [Naming.NoModulePrefix: error] the function name repeats the module segment pool\n"
  <> "fixtures/cli/../cli/pool.gleam:3:10: [Lint.NoNestedCase: error] case nested inside case, factor it into a helper\n"
  <> "fixtures/cli/../cli/same_line.gleam:2:30: [Lint.NoNestedCase: error] case nested inside case, factor it into a helper\n"
  <> "fixtures/cli/../cli/same_line.gleam:2:43: [Lint.NoErrorReasonDiscard: error] Error payload discarded while recovering: bind it or pass the reason up\n"
  <> "fixtures/cli/../cli/sub/a.gleam:3:10: [Lint.NoNestedCase: error] case nested inside case, factor it into a helper\n"
  <> "fixtures/cli/../cli/sub/b.gleam:3:5: [Lint.NoErrorReasonDiscard: error] Error payload discarded while recovering: bind it or pass the reason up\n"
  <> "fixtures/cli/../cli/taste.gleam:3:15: [Lint.NoNestedCase: error] case nested inside case, factor it into a helper\n"
  <> "fixtures/cli/../cli/twin.gleam:2:5: [nolint: error] stale nolint suppression, no Lint.NoErrorDiscard offense starts on line 2\n"
  <> "fixtures/cli/../cli/twin.gleam:2:5: [nolint: error] stale nolint suppression, no Lint.NoNestedCase offense starts on line 2\n"
  <> "fixtures/cli/../good.gleam:3:10: [Lint.NoNestedCase: error] case nested inside case, factor it into a helper\n"
  <> "11 offense(s)\n2 diagnostic(s)"

/// The followed stat failure of the expand target.
pub const expand_target_follow = "could not read build/expand-target"

/// The usage line of the help text.
pub const usage_line =
  "Usage: dream_standards [options] [paths...] [-- paths...]"

/// The JSON flag in the usage.
pub const help_json_flag = "--json"

/// warn_fails in the usage.
pub const help_warn_fails = "warn_fails"

/// The plan's example: the source of fixtures/good.gleam, byte for byte.
pub const good_source =
  "pub fn grade(score: Int) -> String {\n"
  <> "  case score {\n"
  <> "    1 -> case score {\n"
  <> "      _ -> \"low\"\n"
  <> "    }\n"
  <> "    _ -> \"high\"\n"
  <> "  }\n"
  <> "}"

/// The inner case of the plan's example: byte 61, line 3 column 5, to the
/// closing brace of the inner case on line 4.
pub fn inner_case_span() -> glance.Span {
  glance.Span(start: 61, end: 96)
}

/// The report of the plan's example: one offense, the nested case.
pub const good_report =
  Ok(
    LintReport(
      source: good_source,
      offenses: [
        dream_standards.Offense(
          path: "fixtures/good.gleam",
          rule: "Lint.NoNestedCase",
          severity: severity.Error,
          span: glance.Span(start: 61, end: 96),
          message: nested_message,
        ),
      ],
    ),
  )

/// The source of test/fixtures/valid.gleam, byte for byte.
pub const valid_test_source =
  "pub fn pick(input: Int) -> Int {\n"
  <> "  case input {\n"
  <> "    _ ->\n"
  <> "      case input {\n"
  <> "        _ -> 1\n"
  <> "      }\n"
  <> "  }\n"
  <> "}\n"

/// The report of the test fixture: the nested case, at the span glance finds.
pub const valid_test_report =
  Ok(
    LintReport(
      source: valid_test_source,
      offenses: [
        dream_standards.Offense(
          path: "test/fixtures/valid.gleam",
          rule: "Lint.NoNestedCase",
          severity: severity.Error,
          span: glance.Span(start: 63, end: 98),
          message: nested_message,
        ),
      ],
    ),
  )

/// The source of fixtures/kind/test/inner.gleam, byte for byte.
pub const mid_path_test_source =
  "pub fn inner_probe(x: Int) -> Int {\n" <> "  x + 1\n" <> "}"

/// The report of the mid-path test file: a test module, so the module prefix
/// rule does not report inner_probe.
pub const mid_path_test_report =
  Ok(LintReport(source: mid_path_test_source, offenses: []))

/// The source of fixtures/noext, byte for byte.
pub const noext_source =
  "pub fn pick(input: Int) -> Int {\n"
  <> "  case input {\n"
  <> "    _ -> case input {\n"
  <> "      _ -> 1\n"
  <> "    }\n"
  <> "  }\n"
  <> "}"

/// The report of the extensionless fixture: the nested case offends once.
pub const noext_report =
  Ok(
    LintReport(
      source: noext_source,
      offenses: [
        dream_standards.Offense(
          path: "fixtures/noext",
          rule: "Lint.NoNestedCase",
          severity: severity.Error,
          span: glance.Span(start: 57, end: 88),
          message: nested_message,
        ),
      ],
    ),
  )

/// The missing file's error: Unavailable, naming the path with simplifile's
/// own detail.
pub const missing_file_error =
  Error(
    Unavailable(
      "could not read no_such_file.gleam: Enoent",
      FileUnreadable(path: "no_such_file.gleam", detail: "Enoent"),
    ),
  )

/// The unparseable file's error: Failed, keeping the path.
pub const unparseable_file_error =
  Error(
    Failed(
      "could not parse fixtures/bad.gleam: UnexpectedToken(Let, Position(0))",
      SourceUnparseable(
        path: "fixtures/bad.gleam",
        detail: "UnexpectedToken(Let, Position(0))",
      ),
    ),
  )

/// The extensionless unparseable file's error: Failed, keeping the path.
pub const unparseable_noext_error =
  Error(
    Failed(
      "could not parse fixtures/bad: UnexpectedToken(Let, Position(0))",
      SourceUnparseable(
        path: "fixtures/bad",
        detail: "UnexpectedToken(Let, Position(0))",
      ),
    ),
  )

/// The formatted report of the plan's example: one line per offense and a
/// summary.
pub const formatted_good_report =
  "fixtures/good.gleam:3:10: [Lint.NoNestedCase] case nested inside case, factor it into a helper\n1 offense(s)"

/// The formatted report of a clean source.
pub const formatted_clean_report = "no offenses"

/// The nolint fixture's suppressed report: the trailing nolint holds, no
/// offenses.
pub fn nolint_fixture_report() -> Result(LintReport, a) {
  let assert Ok(source) = simplifile.read("fixtures/nolint.gleam")
  Ok(LintReport(source: source, offenses: []))
}

/// The corpus row's rule message for the user module's prefix.
pub const corpus_user_prefix_message =
  "the function name repeats the module segment user"
