//// The golden outputs the CLI suite pins whole-value: the human form, the
//// JSON form, and the diagnostics, exactly as the tool produced them.

import dream_errors.{Failed, Unavailable}
import dream_quality.{
  type LintReport, FileUnreadable, LintReport, SourceUnparseable,
}
import dream_quality/severity
import glance
import glexer
import glexer/token
import simplifile

/// The offense message the nested case rule always carries.
pub const nested_message = "case nested inside case, factor it into a helper"

/// The offense message of Lint.NoErrorDiscard.
pub const discard_message =
  "This pattern drops the reason. Name it and use it. If there is no reason, write `Error(Nil)`."

/// The rules of a run with the core rules of the tests, in the JSON form.
pub const core_rules_json =
  "[{\"name\":\"Lint.NoNestedCase\",\"severity\":\"error\",\"scope\":\"each_file\",\"include\":[],\"exclude\":[],\"settings\":{\"max_depth\":1},\"why\":null,\"link\":null},"
  <> "{\"name\":\"Lint.NoErrorDiscard\",\"severity\":\"error\",\"scope\":\"each_file\",\"include\":[],\"exclude\":[],\"settings\":{},\"why\":null,\"link\":null},"
  <> "{\"name\":\"Naming.NoModulePrefix\",\"severity\":\"error\",\"scope\":\"each_file\",\"include\":[],\"exclude\":[],\"settings\":{},\"why\":null,\"link\":null}]"

/// The rules of the kitchen-sink run in the JSON form: NoErrorDiscard
/// is off, and NoModulePrefix is a warning that skips the named folder.
pub const kitchen_sink_rules_json =
  "[{\"name\":\"Lint.NoNestedCase\",\"severity\":\"error\",\"scope\":\"each_file\",\"include\":[],\"exclude\":[],\"settings\":{\"max_depth\":1},\"why\":null,\"link\":null},"
  <> "{\"name\":\"Lint.NoErrorDiscard\",\"severity\":\"off\",\"scope\":\"each_file\",\"include\":[],\"exclude\":[],\"settings\":{},\"why\":null,\"link\":null},"
  <> "{\"name\":\"Naming.NoModulePrefix\",\"severity\":\"warn\",\"scope\":\"each_file\",\"include\":[],\"exclude\":[\"**/named/**\"],\"settings\":{},\"why\":null,\"link\":null}]"

/// The human form of the pool fixture's two offenses.
pub const pool_human =
  "Lint.NoNestedCase, 1 error\n"
  <> "fixtures/cli/pool.gleam:3:10: [Lint.NoNestedCase] case nested inside case, factor it into a helper\n"
  <> "\n"
  <> "Naming.NoModulePrefix, 1 error\n"
  <> "fixtures/cli/pool.gleam:1:1: [Naming.NoModulePrefix] the function name starts with the module name pool: remove it, or name the module after its subject\n"
  <> "\n"
  <> "2 problems."

/// The parse diagnostic of the broken CLI fixture.
pub const broken_diagnostic =
  "fixtures/cli/broken.gleam:1:16: could not parse: unexpected token \"{\""

/// The run of the broken and pool fixtures: the diagnostic first, then the
/// offenses of the file that parsed, then both summaries.
pub const parse_and_continue =
  "fixtures/cli/broken.gleam:1:16: could not parse: unexpected token \"{\"\n"
  <> "\n"
  <> "Lint.NoNestedCase, 1 error\n"
  <> "fixtures/cli/pool.gleam:3:10: [Lint.NoNestedCase] case nested inside case, factor it into a helper\n"
  <> "\n"
  <> "Naming.NoModulePrefix, 1 error\n"
  <> "fixtures/cli/pool.gleam:1:1: [Naming.NoModulePrefix] the function name starts with the module name pool: remove it, or name the module after its subject\n"
  <> "\n"
  <> "The run stopped with 1 diagnostic, so it is not complete. 2 problems."

/// The walk of fixtures/cli: the walked files in path order, with the
/// grapheme column for the emoji clause.
pub const cli_walk =
  "fixtures/cli/broken.gleam:1:16: could not parse: unexpected token \"{\"\n"
  <> "\n"
  <> "Lint.NoErrorDiscard, 2 errors\n"
  <> "fixtures/cli/same_line.gleam:2:49: [Lint.NoErrorDiscard] "
  <> discard_message
  <> "\n"
  <> "fixtures/cli/sub/b.gleam:3:5: [Lint.NoErrorDiscard] "
  <> discard_message
  <> "\n"
  <> "\n"
  <> "Lint.NoNestedCase, 5 errors\n"
  <> "fixtures/cli/café.gleam:3:12: [Lint.NoNestedCase] case nested inside case, factor it into a helper\n"
  <> "fixtures/cli/pool.gleam:3:10: [Lint.NoNestedCase] case nested inside case, factor it into a helper\n"
  <> "fixtures/cli/same_line.gleam:2:30: [Lint.NoNestedCase] case nested inside case, factor it into a helper\n"
  <> "fixtures/cli/sub/a.gleam:3:10: [Lint.NoNestedCase] case nested inside case, factor it into a helper\n"
  <> "fixtures/cli/taste.gleam:3:15: [Lint.NoNestedCase] case nested inside case, factor it into a helper\n"
  <> "\n"
  <> "Naming.NoModulePrefix, 1 error\n"
  <> "fixtures/cli/pool.gleam:1:1: [Naming.NoModulePrefix] the function name starts with the module name pool: remove it, or name the module after its subject\n"
  <> "\n"
  <> "nolint, 2 errors\n"
  <> "fixtures/cli/twin.gleam:2:5: [nolint] stale nolint suppression, no Lint.NoErrorDiscard offense starts on line 2\n"
  <> "fixtures/cli/twin.gleam:2:5: [nolint] stale nolint suppression, no Lint.NoNestedCase offense starts on line 2\n"
  <> "\n"
  <> "The run stopped with 1 diagnostic, so it is not complete. 10 problems."

/// The sorted offenses of the three fixtures in the JSON form: pool first
/// (two offenses, line 1 before line 3), then sub/a, then sub/b.
pub const json_sorted_offenses =
  "{\"schema_version\":1,\"rules\":"
  <> core_rules_json
  <> ",\"diagnostics\":[],\"offenses\":["
  <> "{\"path\":\"fixtures/cli/pool.gleam\",\"line\":1,\"column\":1,\"rule\":\"Naming.NoModulePrefix\",\"severity\":\"error\",\"message\":\"the function name starts with the module name pool: remove it, or name the module after its subject\",\"link\":null},"
  <> "{\"path\":\"fixtures/cli/pool.gleam\",\"line\":3,\"column\":10,\"rule\":\"Lint.NoNestedCase\",\"severity\":\"error\",\"message\":\""
  <> nested_message
  <> "\",\"link\":null},"
  <> "{\"path\":\"fixtures/cli/sub/a.gleam\",\"line\":3,\"column\":10,\"rule\":\"Lint.NoNestedCase\",\"severity\":\"error\",\"message\":\""
  <> nested_message
  <> "\",\"link\":null},"
  <> "{\"path\":\"fixtures/cli/sub/b.gleam\",\"line\":3,\"column\":5,\"rule\":\"Lint.NoErrorDiscard\",\"severity\":\"error\",\"message\":\""
  <> discard_message
  <> "\",\"link\":null}],\"not_run\":[]}"

/// The JSON of a clean run: the schema version and the empty lists.
pub const json_clean =
  "{\"schema_version\":1,\"rules\":"
  <> core_rules_json
  <> ",\"diagnostics\":[],\"offenses\":[],\"not_run\":[]}"

/// The JSON of an unknown option before --json: the argument error in the
/// command line's chosen form.
pub const json_arg_error =
  "{\"schema_version\":1,\"rules\":"
  <> core_rules_json
  <> ",\"diagnostics\":[{\"path\":\"\",\"line\":null,\"column\":null,\"message\":\"unknown option: -x\"}],\"offenses\":[],\"not_run\":[]}"

/// The prefix of the JSON parse diagnostic: the shape around glance's own
/// detail, which is pinned separately.
pub const json_parse_prefix =
  "{\"schema_version\":1,\"rules\":"
  <> core_rules_json
  <> ",\"diagnostics\":[{\"path\":\"fixtures/cli/broken.gleam\",\"line\":1,\"column\":16,\"message\":\"could not parse:"

/// The suffix of the JSON form with no offenses.
pub const json_parse_suffix = "\"}],\"offenses\":[],\"not_run\":[]}"

/// The diagnostics sorted by path: the broken parse before the non-Gleam
/// file, however the targets were given.
pub const diagnostics_sorted =
  "fixtures/cli/broken.gleam:1:16: could not parse: unexpected token \"{\"\n"
  <> "fixtures/cli/notes.txt: not a Gleam file\n"
  <> "\n"
  <> "The run stopped with 2 diagnostics, so it is not complete. No problems."

/// The doubly-targeted locked directory: the walk from the parent and the
/// walk of the target each report the unreadable directory.
pub const create_double_locked =
  "build/double-locked/sub/inner: could not read: Permission denied\n"
  <> "build/double-locked/sub/inner: could not read: Permission denied\n"
  <> "\n"
  <> "The run stopped with 2 diagnostics, so it is not complete. No problems."

/// The warning-only run with warn_fails off: the warning in the human form,
/// exit 0. The package directory names the run.
pub fn format_warn_only_off(name: String) -> String {
  "Naming.NoModulePrefix, 1 warning\nbuild/test-cli-warnfails-"
  <> name
  <> "/src/warn.gleam:1:1: [Naming.NoModulePrefix] the function name starts with the module name warn: remove it, or name the module after its subject\n\n1 problem."
}

/// The severities of the kitchen-sink standards in the JSON form: the module prefix is a
/// warning, the error discard is off, and the nested case is an error.
pub const json_severities =
  "{\"schema_version\":1,\"rules\":"
  <> kitchen_sink_rules_json
  <> ",\"diagnostics\":[],\"offenses\":["
  <> "{\"path\":\"build/test-cli-severities/src/mixed.gleam\",\"line\":1,\"column\":1,\"rule\":\"Naming.NoModulePrefix\",\"severity\":\"warn\",\"message\":\"the function name starts with the module name mixed: remove it, or name the module after its subject\",\"link\":null},"
  <> "{\"path\":\"build/test-cli-severities/src/mixed.gleam\",\"line\":4,\"column\":18,\"rule\":\"Lint.NoNestedCase\",\"severity\":\"error\",\"message\":\""
  <> nested_message
  <> "\",\"link\":null}],\"not_run\":[]}"

/// The rule exclude at work: the excluded rule stays silent, the nested case
/// does not.
pub const json_rule_exclude =
  "{\"schema_version\":1,\"rules\":"
  <> kitchen_sink_rules_json
  <> ",\"diagnostics\":[],\"offenses\":["
  <> "{\"path\":\"build/test-cli-exclude/src/named/pool.gleam\",\"line\":3,\"column\":10,\"rule\":\"Lint.NoNestedCase\",\"severity\":\"error\",\"message\":\""
  <> nested_message
  <> "\",\"link\":null}],\"not_run\":[]}"

/// The walk of the kitchen-sink package's src: the run's exclude keeps
/// whole_file.gleam out. The package directory names the walk.
pub fn create_config_package_walk(name: String) -> String {
  let root = "build/test-cli-" <> name
  "Lint.NoNestedCase, 2 errors\n"
  <> root
  <> "/src/mixed.gleam:4:18: [Lint.NoNestedCase] "
  <> nested_message
  <> "\n"
  <> root
  <> "/src/named/pool.gleam:3:10: [Lint.NoNestedCase] "
  <> nested_message
  <> "\n\nNaming.NoModulePrefix, 1 warning\n"
  <> root
  <> "/src/mixed.gleam:1:1: [Naming.NoModulePrefix] the function name starts with the module name mixed: remove it, or name the module after its subject\n\n"
  <> "Off: Lint.NoErrorDiscard\n3 problems."
}

/// The repo-root walk under the repo's own standards: the root fixtures
/// offend, and the two places in test with deliberate offenses are left
/// out.
pub const repo_walk =
  "fixtures/bad.gleam:1:1: could not parse: unexpected token \"let\"\n"
  <> "fixtures/cli/broken.gleam:1:16: could not parse: unexpected token \"{\"\n"
  <> "\n"
  <> "Lint.NoErrorDiscard, 2 errors\n"
  <> "fixtures/cli/same_line.gleam:2:49: [Lint.NoErrorDiscard] "
  <> discard_message
  <> "\n"
  <> "fixtures/cli/sub/b.gleam:3:5: [Lint.NoErrorDiscard] "
  <> discard_message
  <> "\n"
  <> "\n"
  <> "Lint.NoNestedCase, 6 errors\n"
  <> "fixtures/cli/café.gleam:3:12: [Lint.NoNestedCase] case nested inside case, factor it into a helper\n"
  <> "fixtures/cli/pool.gleam:3:10: [Lint.NoNestedCase] case nested inside case, factor it into a helper\n"
  <> "fixtures/cli/same_line.gleam:2:30: [Lint.NoNestedCase] case nested inside case, factor it into a helper\n"
  <> "fixtures/cli/sub/a.gleam:3:10: [Lint.NoNestedCase] case nested inside case, factor it into a helper\n"
  <> "fixtures/cli/taste.gleam:3:15: [Lint.NoNestedCase] case nested inside case, factor it into a helper\n"
  <> "fixtures/good.gleam:3:10: [Lint.NoNestedCase] case nested inside case, factor it into a helper\n"
  <> "\n"
  <> "Naming.NoModulePrefix, 1 error\n"
  <> "fixtures/cli/pool.gleam:1:1: [Naming.NoModulePrefix] the function name starts with the module name pool: remove it, or name the module after its subject\n"
  <> "\n"
  <> "nolint, 2 errors\n"
  <> "fixtures/cli/twin.gleam:2:5: [nolint] stale nolint suppression, no Lint.NoErrorDiscard offense starts on line 2\n"
  <> "fixtures/cli/twin.gleam:2:5: [nolint] stale nolint suppression, no Lint.NoNestedCase offense starts on line 2\n"
  <> "\n"
  <> "The run stopped with 2 diagnostics, so it is not complete. 11 problems."

/// The no-argument run: only the configured paths are walked, and they are
/// clean.
pub const configured_run_clean = "No problems."

/// The missing path as a read diagnostic.
pub const missing_path =
  "fixtures/cli/missing.gleam: no such file or folder\n"
  <> "\n"
  <> "The run stopped with 1 diagnostic, so it is not complete. No problems."

/// The unknown option, named.
pub const unknown_option =
  "unknown option: --nope\n"
  <> "\n"
  <> "The run stopped with 1 diagnostic, so it is not complete. No problems."

/// The single-dash argument as an option error.
pub const single_dash_option =
  "unknown option: -x\n"
  <> "\n"
  <> "The run stopped with 1 diagnostic, so it is not complete. No problems."

/// The root target: the canonical form keeps the leading slash, and discovery
/// finds no package at or above it.
pub const root_target =
  "/: no gleam.toml in this folder or in a folder above it\n"
  <> "\n"
  <> "The run stopped with 1 diagnostic, so it is not complete. No problems."

/// The explicit non-Gleam file target as a diagnostic.
pub const non_gleam_file =
  "fixtures/cli/notes.txt: not a Gleam file\n"
  <> "\n"
  <> "The run stopped with 1 diagnostic, so it is not complete. No problems."

/// The two stale suppressions of the twin fixture, at the same spot: the
/// sort falls through to the rule.
pub const twin_stale =
  "nolint, 2 errors\n"
  <> "fixtures/cli/twin.gleam:2:5: [nolint] stale nolint suppression, no Lint.NoErrorDiscard offense starts on line 2\n"
  <> "fixtures/cli/twin.gleam:2:5: [nolint] stale nolint suppression, no Lint.NoNestedCase offense starts on line 2\n"
  <> "\n"
  <> "2 problems."

/// The same_line fixture's two offenses: the nested case and the error
/// discard on one line, ordered by column.
pub const same_line_pair =
  "Lint.NoErrorDiscard, 1 error\n"
  <> "fixtures/cli/same_line.gleam:2:49: [Lint.NoErrorDiscard] "
  <> discard_message
  <> "\n"
  <> "\n"
  <> "Lint.NoNestedCase, 1 error\n"
  <> "fixtures/cli/same_line.gleam:2:30: [Lint.NoNestedCase] case nested inside case, factor it into a helper\n"
  <> "\n"
  <> "2 problems."

/// The not-a-directory diagnostic: a plain file stands where a directory
/// should be.
pub const not_a_directory =
  "build/notdir/gleam.toml: could not read: Not a directory\n"
  <> "\n"
  <> "The run stopped with 1 diagnostic, so it is not complete. No problems."

/// The locked target's manifest stat failure, for the locked directory name.
pub fn create_locked_manifest(name: String) -> String {
  "build/"
  <> name
  <> "/gleam.toml: could not read: Permission denied\n\n"
  <> "The run stopped with 1 diagnostic, so it is not complete. No problems."
}

/// The locked tree: the broken entries as diagnostics sorted by path, and
/// the files beside them as offenses, one per rule.
pub const create_locked_tree =
  "build/locked-tree/inner-tree/deeplink.gleam: could not read: Permission denied\n"
  <> "build/locked-tree/inner-tree/locked: could not read: Permission denied\n"
  <> "\n"
  <> "Lint.NoErrorDiscard, 1 error\n"
  <> "build/locked-tree/inner-tree/b.gleam:3:5: [Lint.NoErrorDiscard] "
  <> discard_message
  <> "\n"
  <> "\n"
  <> "Lint.NoNestedCase, 1 error\n"
  <> "build/locked-tree/inner-tree/a.gleam:3:10: [Lint.NoNestedCase] case nested inside case, factor it into a helper\n"
  <> "\n"
  <> "The run stopped with 2 diagnostics, so it is not complete. 2 problems."

/// The stat failure inside the locked directory: the gen/ entry is treated
/// as source, and its own stat fails.
pub const pkgmix_stat_failure =
  "build/pkgmix/locked444/gen: could not read: Permission denied\n"
  <> "build/pkgmix/locked444/gleam.toml: could not read: Permission denied\n"
  <> "\n"
  <> "The run stopped with 2 diagnostics, so it is not complete. No problems."

/// The symlink cycle: the file offends once, the cycle contributes nothing.
pub const cycle_skipped =
  "Lint.NoNestedCase, 1 error\n"
  <> "build/cycle/dir/a.gleam:3:10: [Lint.NoNestedCase] case nested inside case, factor it into a helper\n"
  <> "\n"
  <> "1 problem."

/// The parent walk with the package root stripped from snapshots: the files
/// keep the target's spelling, and the snapshot paths are root-relative.
pub const parent_walk =
  "fixtures/cli/../bad.gleam:1:1: could not parse: unexpected token \"let\"\n"
  <> "fixtures/cli/../cli/broken.gleam:1:16: could not parse: unexpected token \"{\"\n"
  <> "\n"
  <> "Lint.NoErrorDiscard, 2 errors\n"
  <> "fixtures/cli/../cli/same_line.gleam:2:49: [Lint.NoErrorDiscard] "
  <> discard_message
  <> "\n"
  <> "fixtures/cli/../cli/sub/b.gleam:3:5: [Lint.NoErrorDiscard] "
  <> discard_message
  <> "\n"
  <> "\n"
  <> "Lint.NoNestedCase, 6 errors\n"
  <> "fixtures/cli/../cli/café.gleam:3:12: [Lint.NoNestedCase] case nested inside case, factor it into a helper\n"
  <> "fixtures/cli/../cli/pool.gleam:3:10: [Lint.NoNestedCase] case nested inside case, factor it into a helper\n"
  <> "fixtures/cli/../cli/same_line.gleam:2:30: [Lint.NoNestedCase] case nested inside case, factor it into a helper\n"
  <> "fixtures/cli/../cli/sub/a.gleam:3:10: [Lint.NoNestedCase] case nested inside case, factor it into a helper\n"
  <> "fixtures/cli/../cli/taste.gleam:3:15: [Lint.NoNestedCase] case nested inside case, factor it into a helper\n"
  <> "fixtures/cli/../good.gleam:3:10: [Lint.NoNestedCase] case nested inside case, factor it into a helper\n"
  <> "\n"
  <> "Naming.NoModulePrefix, 1 error\n"
  <> "fixtures/cli/../cli/pool.gleam:1:1: [Naming.NoModulePrefix] the function name starts with the module name pool: remove it, or name the module after its subject\n"
  <> "\n"
  <> "nolint, 2 errors\n"
  <> "fixtures/cli/../cli/twin.gleam:2:5: [nolint] stale nolint suppression, no Lint.NoErrorDiscard offense starts on line 2\n"
  <> "fixtures/cli/../cli/twin.gleam:2:5: [nolint] stale nolint suppression, no Lint.NoNestedCase offense starts on line 2\n"
  <> "\n"
  <> "The run stopped with 2 diagnostics, so it is not complete. 11 problems."

/// The followed stat failure of the expand target.
pub const expand_target_follow = "could not read: "

/// The usage line of the help text.
pub const usage_line = "Usage: dream_quality [options] [paths...] [-- paths...]"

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
pub fn get_inner_case_span() -> glance.Span {
  glance.Span(start: 61, end: 96)
}

/// The report of the plan's example: one offense, the nested case.
pub const good_report =
  Ok(
    LintReport(
      source: good_source,
      offenses: [
        dream_quality.Offense(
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
  "pub fn get_choice(input: Int) -> Int {\n"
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
        dream_quality.Offense(
          path: "test/fixtures/valid.gleam",
          rule: "Lint.NoNestedCase",
          severity: severity.Error,
          span: glance.Span(start: 69, end: 104),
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
        dream_quality.Offense(
          path: "fixtures/noext",
          rule: "Lint.NoNestedCase",
          severity: severity.Error,
          span: glance.Span(start: 57, end: 88),
          message: nested_message,
        ),
      ],
    ),
  )

/// The missing file's error: Unavailable, naming the path, with
/// simplifile's error as the typed cause.
pub const missing_file_error =
  Error(
    Unavailable(
      "could not read no_such_file.gleam",
      FileUnreadable(path: "no_such_file.gleam", cause: simplifile.Enoent),
    ),
  )

/// The unparseable file's error: Failed, keeping the path and the place
/// where the parser stopped, the `let` at the start of the file.
pub const unparseable_file_error =
  Error(
    Failed(
      "could not parse fixtures/bad.gleam",
      SourceUnparseable(
        path: "fixtures/bad.gleam",
        line: 1,
        column: 1,
        cause: glance.UnexpectedToken(token.Let, glexer.Position(0)),
      ),
    ),
  )

/// The extensionless unparseable file's error: Failed, keeping the path.
pub const unparseable_noext_error =
  Error(
    Failed(
      "could not parse fixtures/bad",
      SourceUnparseable(
        path: "fixtures/bad",
        line: 1,
        column: 1,
        cause: glance.UnexpectedToken(token.Let, glexer.Position(0)),
      ),
    ),
  )

/// The nolint fixture's suppressed report: the directive above the function
/// holds, no offenses.
pub fn get_nolint_fixture_report() -> Result(LintReport, a) {
  let assert Ok(source) = simplifile.read("fixtures/nolint.gleam")
  Ok(LintReport(source: source, offenses: []))
}
