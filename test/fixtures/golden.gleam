//// The golden outputs the CLI suite pins whole-value: the human form, the
//// JSON form, and the diagnostics, exactly as the tool produced them.

import dream_errors.{Failed, Unavailable}
import dream_standards.{
  type LintReport, FileUnreadable, LintReport, SourceUnparseable,
}
import dream_standards/severity
import glance
import glexer
import glexer/token
import simplifile

/// The offense message the nested case rule always carries.
pub const nested_message = "case nested inside case, factor it into a helper"

/// The offense message the reason-discard rule always carries.
pub const discard_message =
  "Error payload discarded while recovering: bind the reason, pass it up, or match Error(Nil) when there is none"

/// The rules of a run with the default rules, in the JSON form.
pub const default_rules_json =
  "[{\"name\":\"Lint.NoNestedCase\",\"severity\":\"error\",\"scope\":\"each_file\",\"include\":[],\"exclude\":[],\"settings\":{\"max_depth\":1},\"standards_url\":\"https://github.com/TrustBound/dream/blob/main/docs/contributing/testing.md#no-nested-cases\"},"
  <> "{\"name\":\"Lint.NoErrorDiscard\",\"severity\":\"error\",\"scope\":\"each_file\",\"include\":[],\"exclude\":[],\"settings\":{},\"standards_url\":\"https://github.com/TrustBound/dream/blob/main/docs/contributing/testing.md#error-handling\"},"
  <> "{\"name\":\"Lint.NoErrorReasonDiscard\",\"severity\":\"error\",\"scope\":\"each_file\",\"include\":[],\"exclude\":[],\"settings\":{},\"standards_url\":\"https://github.com/TrustBound/dream/blob/main/docs/contributing/testing.md#error-handling\"},"
  <> "{\"name\":\"Naming.NoModulePrefix\",\"severity\":\"error\",\"scope\":\"each_file\",\"include\":[],\"exclude\":[],\"settings\":{},\"standards_url\":\"https://github.com/TrustBound/dream/blob/main/docs/reference/naming-conventions.md#module-namespace\"}]"

/// The rules of the kitchen-sink run in the JSON form: NoErrorReasonDiscard
/// is off, and NoModulePrefix is a warning that skips the named folder.
pub const kitchen_sink_rules_json =
  "[{\"name\":\"Lint.NoNestedCase\",\"severity\":\"error\",\"scope\":\"each_file\",\"include\":[],\"exclude\":[],\"settings\":{\"max_depth\":1},\"standards_url\":\"https://github.com/TrustBound/dream/blob/main/docs/contributing/testing.md#no-nested-cases\"},"
  <> "{\"name\":\"Lint.NoErrorDiscard\",\"severity\":\"error\",\"scope\":\"each_file\",\"include\":[],\"exclude\":[],\"settings\":{},\"standards_url\":\"https://github.com/TrustBound/dream/blob/main/docs/contributing/testing.md#error-handling\"},"
  <> "{\"name\":\"Lint.NoErrorReasonDiscard\",\"severity\":\"off\",\"scope\":\"each_file\",\"include\":[],\"exclude\":[],\"settings\":{},\"standards_url\":\"https://github.com/TrustBound/dream/blob/main/docs/contributing/testing.md#error-handling\"},"
  <> "{\"name\":\"Naming.NoModulePrefix\",\"severity\":\"warn\",\"scope\":\"each_file\",\"include\":[],\"exclude\":[\"**/named/**\"],\"settings\":{},\"standards_url\":\"https://github.com/TrustBound/dream/blob/main/docs/reference/naming-conventions.md#module-namespace\"}]"

/// The offense message the Nil-body discard rule always carries.
pub const nil_discard_message =
  "Error payload discarded into a Nil body, the failure is swallowed: bind the reason or return it"

/// The human form of the pool fixture's two offenses.
pub const pool_human =
  "fixtures/cli/pool.gleam:1:1: [Naming.NoModulePrefix: error] the function name starts with the module name pool: remove it, or start the name with a verb\n"
  <> "fixtures/cli/pool.gleam:3:10: [Lint.NoNestedCase: error] case nested inside case, factor it into a helper\n"
  <> "2 offense(s)"

/// The parse diagnostic of the broken CLI fixture.
pub const broken_diagnostic =
  "fixtures/cli/broken.gleam:1:16: could not parse: unexpected token \"{\""

/// The run of the broken and pool fixtures: the diagnostic first, then the
/// offenses of the file that parsed, then both summaries.
pub const parse_and_continue =
  broken_diagnostic
  <> "\n"
  <> "fixtures/cli/pool.gleam:1:1: [Naming.NoModulePrefix: error] the function name starts with the module name pool: remove it, or start the name with a verb\n"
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
  <> "fixtures/cli/pool.gleam:1:1: [Naming.NoModulePrefix: error] the function name starts with the module name pool: remove it, or start the name with a verb\n"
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
  "{\"schema_version\":3,\"rules\":"
  <> default_rules_json
  <> ",\"diagnostics\":[],\"offenses\":["
  <> "{\"path\":\"fixtures/cli/pool.gleam\",\"line\":1,\"column\":1,\"rule\":\"Naming.NoModulePrefix\",\"severity\":\"error\",\"message\":\"the function name starts with the module name pool: remove it, or start the name with a verb\",\"standards_url\":\"https://github.com/TrustBound/dream/blob/main/docs/reference/naming-conventions.md#module-namespace\"},"
  <> "{\"path\":\"fixtures/cli/pool.gleam\",\"line\":3,\"column\":10,\"rule\":\"Lint.NoNestedCase\",\"severity\":\"error\",\"message\":\""
  <> nested_message
  <> "\",\"standards_url\":\"https://github.com/TrustBound/dream/blob/main/docs/contributing/testing.md#no-nested-cases\"},"
  <> "{\"path\":\"fixtures/cli/sub/a.gleam\",\"line\":3,\"column\":10,\"rule\":\"Lint.NoNestedCase\",\"severity\":\"error\",\"message\":\""
  <> nested_message
  <> "\",\"standards_url\":\"https://github.com/TrustBound/dream/blob/main/docs/contributing/testing.md#no-nested-cases\"},"
  <> "{\"path\":\"fixtures/cli/sub/b.gleam\",\"line\":3,\"column\":5,\"rule\":\"Lint.NoErrorReasonDiscard\",\"severity\":\"error\",\"message\":\""
  <> discard_message
  <> "\",\"standards_url\":\"https://github.com/TrustBound/dream/blob/main/docs/contributing/testing.md#error-handling\"}]}"

/// The JSON of a clean run: the schema version and the empty lists.
pub const json_clean =
  "{\"schema_version\":3,\"rules\":"
  <> default_rules_json
  <> ",\"diagnostics\":[],\"offenses\":[]}"

/// The JSON of an unknown option before --json: the argument error in the
/// command line's chosen form.
pub const json_arg_error =
  "{\"schema_version\":3,\"rules\":"
  <> default_rules_json
  <> ",\"diagnostics\":[{\"path\":\"\",\"line\":null,\"column\":null,\"message\":\"unknown option: -x\"}],\"offenses\":[]}"

/// The prefix of the JSON parse diagnostic: the shape around glance's own
/// detail, which is pinned separately.
pub const json_parse_prefix =
  "{\"schema_version\":3,\"rules\":"
  <> default_rules_json
  <> ",\"diagnostics\":[{\"path\":\"fixtures/cli/broken.gleam\",\"line\":1,\"column\":16,\"message\":\"could not parse:"

/// The suffix of the JSON form with no offenses.
pub const json_parse_suffix = "\"}],\"offenses\":[]}"

/// The diagnostics sorted by path: the broken parse before the non-Gleam
/// file, however the targets were given.
pub const diagnostics_sorted =
  broken_diagnostic
  <> "\n"
  <> "fixtures/cli/notes.txt: not a Gleam file\n"
  <> "0 offense(s)\n2 diagnostic(s)"

/// The doubly-targeted locked directory: the walk from the parent and the
/// walk of the target each report the unreadable directory.
pub const create_double_locked =
  "build/double-locked/sub/inner: could not read: Permission denied\n"
  <> "build/double-locked/sub/inner: could not read: Permission denied\n"
  <> "0 offense(s)\n2 diagnostic(s)"

/// The warning-only run with warn_fails off: the warning in the human form,
/// exit 0. The package directory names the run.
pub fn format_warn_only_off(name: String) -> String {
  "build/test-cli-warnfails-"
  <> name
  <> "/src/warn.gleam:1:1: [Naming.NoModulePrefix: warn] the function name starts with the module name warn: remove it, or start the name with a verb\n1 offense(s)"
}

/// The severities of the kitchen-sink standards in the JSON form: the module prefix is a
/// warning, the error discard is off, and the nested case is an error.
pub const json_severities =
  "{\"schema_version\":3,\"rules\":"
  <> kitchen_sink_rules_json
  <> ",\"diagnostics\":[],\"offenses\":["
  <> "{\"path\":\"build/test-cli-severities/src/mixed.gleam\",\"line\":1,\"column\":1,\"rule\":\"Naming.NoModulePrefix\",\"severity\":\"warn\",\"message\":\"the function name starts with the module name mixed: remove it, or start the name with a verb\",\"standards_url\":\"https://github.com/TrustBound/dream/blob/main/docs/reference/naming-conventions.md#module-namespace\"},"
  <> "{\"path\":\"build/test-cli-severities/src/mixed.gleam\",\"line\":4,\"column\":18,\"rule\":\"Lint.NoNestedCase\",\"severity\":\"error\",\"message\":\""
  <> nested_message
  <> "\",\"standards_url\":\"https://github.com/TrustBound/dream/blob/main/docs/contributing/testing.md#no-nested-cases\"}]}"

/// The rule exclude at work: the excluded rule stays silent, the nested case
/// does not.
pub const json_rule_exclude =
  "{\"schema_version\":3,\"rules\":"
  <> kitchen_sink_rules_json
  <> ",\"diagnostics\":[],\"offenses\":["
  <> "{\"path\":\"build/test-cli-exclude/src/named/pool.gleam\",\"line\":3,\"column\":10,\"rule\":\"Lint.NoNestedCase\",\"severity\":\"error\",\"message\":\""
  <> nested_message
  <> "\",\"standards_url\":\"https://github.com/TrustBound/dream/blob/main/docs/contributing/testing.md#no-nested-cases\"}]}"

/// The walk of the kitchen-sink package's src: the run's exclude keeps
/// whole_file.gleam out. The package directory names the walk.
pub fn create_config_package_walk(name: String) -> String {
  let root = "build/test-cli-" <> name
  root
  <> "/src/mixed.gleam:1:1: [Naming.NoModulePrefix: warn] the function name starts with the module name mixed: remove it, or start the name with a verb\n"
  <> root
  <> "/src/mixed.gleam:4:18: [Lint.NoNestedCase: error] "
  <> nested_message
  <> "\n"
  <> root
  <> "/src/named/pool.gleam:3:10: [Lint.NoNestedCase: error] "
  <> nested_message
  <> "\n3 offense(s)"
}

/// The repo-root walk under the repo's own standards: the corpus and the
/// root fixtures offend, and the two places in test with deliberate offenses
/// are left out. The corpus copies the Dream docs, whose controllers take
/// three parameters without a label, so the parameter rule reports them.
pub const repo_walk =
  "fixtures/bad.gleam:1:1: could not parse: unexpected token \"let\"\n"
  <> "fixtures/cli/broken.gleam:1:16: could not parse: unexpected token \"{\"\n"
  <> "corpus/snippets/contributing_testing_benchmark.gleam:32:1: [Functions.FewParameters: error] add_resource_routes has 3 parameters without a label, the most is 2: label them, or take a record\n"
  <> "corpus/snippets/contributing_testing_benchmark.gleam:56:1: [Functions.FewParameters: error] time_lookups has 3 parameters without a label, the most is 2: label them, or take a record\n"
  <> "corpus/snippets/contributing_testing_benchmark.gleam:66:1: [Functions.FewParameters: error] repeat_lookups has 3 parameters without a label, the most is 2: label them, or take a record\n"
  <> "corpus/snippets/contributing_testing_standards.gleam:75:7: [Lint.NoNestedCase: error] case nested inside case, factor it into a helper\n"
  <> "corpus/snippets/contributing_testing_standards.gleam:104:5: [Lint.NoErrorReasonDiscard: error] "
  <> discard_message
  <> "\n"
  <> "corpus/snippets/design_principles_builder.gleam:11:1: [Functions.FewParameters: error] show_home has 3 parameters without a label, the most is 2: label them, or take a record\n"
  <> "corpus/snippets/design_principles_closures.gleam:31:1: [Functions.FewParameters: error] controller has 3 parameters without a label, the most is 2: label them, or take a record\n"
  <> "corpus/snippets/design_principles_explicit.gleam:32:1: [Functions.FewParameters: error] show_home has 3 parameters without a label, the most is 2: label them, or take a record\n"
  <> "corpus/snippets/design_principles_implicit.gleam:35:1: [Functions.FewParameters: error] show_home has 3 parameters without a label, the most is 2: label them, or take a record\n"
  <> "corpus/snippets/design_principles_middleware.gleam:33:1: [Functions.FewParameters: error] require_user has 4 parameters without a label, the most is 2: label them, or take a record\n"
  <> "corpus/snippets/design_principles_middleware.gleam:45:1: [Functions.FewParameters: error] require_admin has 4 parameters without a label, the most is 2: label them, or take a record\n"
  <> "corpus/snippets/design_principles_middleware.gleam:64:1: [Functions.FewParameters: error] show_admin_page has 3 parameters without a label, the most is 2: label them, or take a record\n"
  <> "corpus/snippets/naming_auth.gleam:88:5: [Lint.NoErrorReasonDiscard: error] "
  <> discard_message
  <> "\n"
  <> "corpus/snippets/naming_builder.gleam:23:1: [Functions.FewParameters: error] index has 3 parameters without a label, the most is 2: label them, or take a record\n"
  <> "corpus/snippets/naming_factory.gleam:54:1: [Functions.FewParameters: error] index has 3 parameters without a label, the most is 2: label them, or take a record\n"
  <> "corpus/snippets/naming_lifecycle.gleam:67:1: [Functions.FewParameters: error] index has 3 parameters without a label, the most is 2: label them, or take a record\n"
  <> "corpus/snippets/naming_modification.gleam:34:1: [Functions.FewParameters: error] index has 3 parameters without a label, the most is 2: label them, or take a record\n"
  <> "corpus/snippets/naming_module_namespace.gleam:24:1: [Functions.FewParameters: error] index has 3 parameters without a label, the most is 2: label them, or take a record\n"
  <> "corpus/snippets/naming_processing.gleam:59:1: [Functions.FewParameters: error] home has 3 parameters without a label, the most is 2: label them, or take a record\n"
  <> "corpus/snippets/naming_variables_abbreviated.gleam:7:1: [Functions.FewParameters: error] show_user has 3 parameters without a label, the most is 2: label them, or take a record\n"
  <> "corpus/snippets/naming_variables_good.gleam:7:1: [Functions.FewParameters: error] show_user has 3 parameters without a label, the most is 2: label them, or take a record\n"
  <> "corpus/snippets/naming_variables_verbose.gleam:7:1: [Functions.FewParameters: error] show_user has 3 parameters without a label, the most is 2: label them, or take a record\n"
  <> "corpus/snippets/readme_json_api.gleam:18:1: [Functions.FewParameters: error] get_user has 3 parameters without a label, the most is 2: label them, or take a record\n"
  <> "fixtures/cli/café.gleam:3:12: [Lint.NoNestedCase: error] case nested inside case, factor it into a helper\n"
  <> "fixtures/cli/pool.gleam:1:1: [Naming.NoModulePrefix: error] the function name starts with the module name pool: remove it, or start the name with a verb\n"
  <> "fixtures/cli/pool.gleam:3:10: [Lint.NoNestedCase: error] case nested inside case, factor it into a helper\n"
  <> "fixtures/cli/same_line.gleam:2:30: [Lint.NoNestedCase: error] case nested inside case, factor it into a helper\n"
  <> "fixtures/cli/same_line.gleam:2:43: [Lint.NoErrorReasonDiscard: error] "
  <> discard_message
  <> "\n"
  <> "fixtures/cli/sub/a.gleam:3:10: [Lint.NoNestedCase: error] case nested inside case, factor it into a helper\n"
  <> "fixtures/cli/sub/b.gleam:3:5: [Lint.NoErrorReasonDiscard: error] "
  <> discard_message
  <> "\n"
  <> "fixtures/cli/taste.gleam:3:15: [Lint.NoNestedCase: error] case nested inside case, factor it into a helper\n"
  <> "fixtures/cli/twin.gleam:2:5: [nolint: error] stale nolint suppression, no Lint.NoErrorDiscard offense starts on line 2\n"
  <> "fixtures/cli/twin.gleam:2:5: [nolint: error] stale nolint suppression, no Lint.NoNestedCase offense starts on line 2\n"
  <> "fixtures/good.gleam:3:10: [Lint.NoNestedCase: error] case nested inside case, factor it into a helper\n"
  <> "34 offense(s)\n2 diagnostic(s)"

/// The no-argument run: only the configured paths are walked, and they are
/// clean.
pub const configured_run_clean = "0 offense(s)"

/// The missing path as a read diagnostic.
pub const missing_path =
  "fixtures/cli/missing.gleam: no such file or folder\n0 offense(s)\n1 diagnostic(s)"

/// The unknown option, named.
pub const unknown_option =
  "unknown option: --nope\n0 offense(s)\n1 diagnostic(s)"

/// The single-dash argument as an option error.
pub const single_dash_option =
  "unknown option: -x\n0 offense(s)\n1 diagnostic(s)"

/// The root target: the canonical form keeps the leading slash, and discovery
/// finds no package at or above it.
pub const root_target =
  "/: no gleam.toml in this folder or in a folder above it\n0 offense(s)\n1 diagnostic(s)"

/// The explicit non-Gleam file target as a diagnostic.
pub const non_gleam_file =
  "fixtures/cli/notes.txt: not a Gleam file\n0 offense(s)\n1 diagnostic(s)"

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
  <> "fixtures/cli/same_line.gleam:2:43: [Lint.NoErrorReasonDiscard: error] Error payload discarded while recovering: bind the reason, pass it up, or match Error(Nil) when there is none\n"
  <> "2 offense(s)"

/// The not-a-directory diagnostic: a plain file stands where a directory
/// should be.
pub const not_a_directory =
  "build/notdir/gleam.toml: could not read: Not a directory\n0 offense(s)\n1 diagnostic(s)"

/// The locked target's manifest stat failure, for the locked directory name.
pub fn create_locked_manifest(name: String) -> String {
  "build/"
  <> name
  <> "/gleam.toml: could not read: Permission denied\n"
  <> "0 offense(s)\n1 diagnostic(s)"
}

/// The locked tree: the broken entries as diagnostics sorted by path, and
/// the files beside them as offenses, one per rule.
pub const create_locked_tree =
  "build/locked-tree/inner-tree/deeplink.gleam: could not read: Permission denied\n"
  <> "build/locked-tree/inner-tree/locked: could not read: Permission denied\n"
  <> "build/locked-tree/inner-tree/a.gleam:3:10: [Lint.NoNestedCase: error] case nested inside case, factor it into a helper\n"
  <> "build/locked-tree/inner-tree/b.gleam:3:5: [Lint.NoErrorReasonDiscard: error] Error payload discarded while recovering: bind the reason, pass it up, or match Error(Nil) when there is none\n"
  <> "2 offense(s)\n2 diagnostic(s)"

/// The stat failure inside the locked directory: the gen/ entry is treated
/// as source, and its own stat fails.
pub const pkgmix_stat_failure =
  "build/pkgmix/locked444/gen: could not read: Permission denied\n"
  <> "build/pkgmix/locked444/gleam.toml: could not read: Permission denied\n"
  <> "0 offense(s)\n2 diagnostic(s)"

/// The symlink cycle: the file offends once, the cycle contributes nothing.
pub const cycle_skipped =
  "build/cycle/dir/a.gleam:3:10: [Lint.NoNestedCase: error] case nested inside case, factor it into a helper\n1 offense(s)"

/// The parent walk with the package root stripped from snapshots: the files
/// keep the target's spelling, and the snapshot paths are root-relative.
pub const parent_walk =
  "fixtures/cli/../bad.gleam:1:1: could not parse: unexpected token \"let\"\n"
  <> "fixtures/cli/../cli/broken.gleam:1:16: could not parse: unexpected token \"{\"\n"
  <> "fixtures/cli/../cli/café.gleam:3:12: [Lint.NoNestedCase: error] case nested inside case, factor it into a helper\n"
  <> "fixtures/cli/../cli/pool.gleam:1:1: [Naming.NoModulePrefix: error] the function name starts with the module name pool: remove it, or start the name with a verb\n"
  <> "fixtures/cli/../cli/pool.gleam:3:10: [Lint.NoNestedCase: error] case nested inside case, factor it into a helper\n"
  <> "fixtures/cli/../cli/same_line.gleam:2:30: [Lint.NoNestedCase: error] case nested inside case, factor it into a helper\n"
  <> "fixtures/cli/../cli/same_line.gleam:2:43: [Lint.NoErrorReasonDiscard: error] Error payload discarded while recovering: bind the reason, pass it up, or match Error(Nil) when there is none\n"
  <> "fixtures/cli/../cli/sub/a.gleam:3:10: [Lint.NoNestedCase: error] case nested inside case, factor it into a helper\n"
  <> "fixtures/cli/../cli/sub/b.gleam:3:5: [Lint.NoErrorReasonDiscard: error] Error payload discarded while recovering: bind the reason, pass it up, or match Error(Nil) when there is none\n"
  <> "fixtures/cli/../cli/taste.gleam:3:15: [Lint.NoNestedCase: error] case nested inside case, factor it into a helper\n"
  <> "fixtures/cli/../cli/twin.gleam:2:5: [nolint: error] stale nolint suppression, no Lint.NoErrorDiscard offense starts on line 2\n"
  <> "fixtures/cli/../cli/twin.gleam:2:5: [nolint: error] stale nolint suppression, no Lint.NoNestedCase offense starts on line 2\n"
  <> "fixtures/cli/../good.gleam:3:10: [Lint.NoNestedCase: error] case nested inside case, factor it into a helper\n"
  <> "11 offense(s)\n2 diagnostic(s)"

/// The followed stat failure of the expand target.
pub const expand_target_follow = "could not read: "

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
pub fn get_inner_case_span() -> glance.Span {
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
        dream_standards.Offense(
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

/// The corpus row's rule message for the user module's prefix.
pub const corpus_user_prefix_message =
  "the function name starts with the module name user: remove it, or start the name with a verb"
