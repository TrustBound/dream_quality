//// The dream_standards engine: snapshots, rules, the runner, and the
//// reporting helpers. Rules are Gleam values, records of metadata plus a
//// check function. The runner composes them over module snapshots.

import dream_errors.{type Error as DreamError, Failed, Invalid, Unavailable}
import dream_standards/internal/byte
import dream_standards/internal/nolint
import dream_standards/internal/walker
import dream_standards/severity.{type Severity}
import glance.{type Module, type Span, Span}
import gleam/int
import gleam/list
import gleam/result
import gleam/string
import simplifile

/// One file, read and parsed, ready for the rules. The runner supplies the
/// path and the module name, because the glance AST carries neither. The kind
/// says what the file is, so rules never guess from the path string.
pub type ModuleSnapshot {
  ModuleSnapshot(
    path: String,
    name: String,
    kind: ModuleKind,
    source: String,
    ast: Module,
  )
}

/// What a file is in the project.
pub type ModuleKind {
  Source
  Test
  Dev
  Fixture
  Generated
}

/// A raw result from one rule. No severity here, configuration decides that.
pub type Finding {
  Finding(span: Span, message: String)
}

/// A rule is data plus functions. Gleam has no type classes, so a rule is a
/// record with a check function, not an impl block. The standards_url links
/// the rule back to the prose it enforces.
pub type Rule {
  Rule(
    name: String,
    department: String,
    description: String,
    standards_url: String,
    default_severity: Severity,
    check: fn(ModuleSnapshot) -> List(Finding),
  )
}

/// An offense with the file, the rule, and the configured severity attached.
pub type Offense {
  Offense(
    path: String,
    rule: String,
    severity: Severity,
    span: Span,
    message: String,
  )
}

/// The tool's own errors. Each maps to the shared ecosystem error, with the
/// tool error kept whole as the cause.
pub type StandardsError {
  /// The config broke a rule: unknown key, bad severity, duplicate rule.
  ConfigInvalid(problem: String)
  /// A file could not be read.
  FileUnreadable(path: String, detail: String)
  /// Gleam source could not be parsed.
  SourceUnparseable(path: String, detail: String)
}

/// The path a tool error names, empty when it names none. The CLI reports
/// diagnostics with the path when there is one.
pub fn error_path(error: StandardsError) -> String {
  case error {
    ConfigInvalid(_) -> ""
    FileUnreadable(path:, ..) -> path
    SourceUnparseable(path:, ..) -> path
  }
}

/// Maps a tool error to the shared Dream error, with the tool error as the
/// cause.
pub fn to_dream_error(error: StandardsError) -> DreamError(StandardsError) {
  case error {
    ConfigInvalid(problem:) -> Invalid("invalid config: " <> problem, error)
    FileUnreadable(path:, detail:) ->
      Unavailable("could not read " <> path <> ": " <> detail, error)
    SourceUnparseable(path:, detail:) ->
      Failed("could not parse " <> path <> ": " <> detail, error)
  }
}

/// The Lint.NoNestedCase rule. A case inside a case is factored into a
/// helper function.
pub fn no_nested_case() -> Rule {
  Rule(
    name: "Lint.NoNestedCase",
    department: "Lint",
    description: "Factor a nested case into a helper.",
    standards_url: "https://github.com/TrustBound/dream/blob/release/3.0.0/docs/reference/design-principles.md",
    default_severity: severity.Error,
    check: check_no_nested_case,
  )
}

/// The Lint.NoErrorDiscard rule. The narrow, dangerous shape: an `Error`
/// pattern whose payload is an unbound discard, `_` or `_reason`, and whose
/// body is `Nil`. The clause swallows the failure whole: the reason never
/// reaches the body, and the clause reads as a success.
pub fn no_error_discard() -> Rule {
  Rule(
    name: "Lint.NoErrorDiscard",
    department: "Lint",
    description: "Never swallow a failure: an Error clause with a Nil body drops the reason entirely.",
    standards_url: "https://github.com/TrustBound/dream/blob/release/3.0.0/docs/contributing/testing.md",
    default_severity: severity.Error,
    check: check_no_error_discard,
  )
}

/// The Lint.NoErrorReasonDiscard rule. The clause recovers — it returns a
/// value or a new error — but the reason never reaches the body: `Error(_)`
/// with a value body, or `Error(_reason)` with any body that is not `Nil`.
pub fn no_error_reason_discard() -> Rule {
  Rule(
    name: "Lint.NoErrorReasonDiscard",
    department: "Lint",
    description: "Never discard the reason: an Error clause that recovers must bind the payload or pass it up.",
    standards_url: "https://github.com/TrustBound/dream/blob/release/3.0.0/docs/contributing/testing.md",
    default_severity: severity.Error,
    check: check_no_error_reason_discard,
  )
}

/// The Naming.NoModulePrefix rule. The module is the namespace: a function
/// whose name repeats the module's last segment says twice what the import
/// already says. `pool_open` in module `pool` fails; `open` passes; a
/// function named exactly after the module passes, the factory exception.
pub fn no_module_prefix() -> Rule {
  Rule(
    name: "Naming.NoModulePrefix",
    department: "Naming",
    description: "The module is the namespace: do not repeat its last segment in function names.",
    standards_url: "https://github.com/TrustBound/dream/blob/release/3.0.0/docs/reference/naming-conventions.md",
    default_severity: severity.Error,
    check: check_no_module_prefix,
  )
}

/// Run the rules over one module snapshot and return the offenses.
pub fn run_rules(rules: List(Rule), snapshot: ModuleSnapshot) -> List(Offense) {
  case rules {
    [] -> []
    [rule, ..rest] ->
      list.append(offenses_for_rule(rule, snapshot), run_rules(rest, snapshot))
  }
}

/// Derive a 1-based line and grapheme column from a byte offset, for
/// reporting. Line boundaries are found by bytes, the line prefix is sliced
/// by bytes, and the column counts graphemes in that prefix.
pub fn convert_byte_to_position(source: String, byte: Int) -> #(Int, Int) {
  find_position_in_lines(string.split(source, "\n"), byte, 1, 0)
}

fn check_no_nested_case(snapshot: ModuleSnapshot) -> List(Finding) {
  list.map(find_walker_nested_case_spans(snapshot.ast), nested_case_finding)
}

fn check_no_error_discard(snapshot: ModuleSnapshot) -> List(Finding) {
  list.filter_map(
    walker.find_unbound_error_payload_spans(snapshot.ast),
    nil_body_finding,
  )
}

fn check_no_error_reason_discard(snapshot: ModuleSnapshot) -> List(Finding) {
  list.filter_map(
    walker.find_unbound_error_payload_spans(snapshot.ast),
    reason_discard_finding,
  )
}

fn check_no_module_prefix(snapshot: ModuleSnapshot) -> List(Finding) {
  case snapshot.kind {
    Test -> []
    _ -> {
      let prefix = module_last_segment(snapshot.name)
      list.filter_map(snapshot.ast.functions, fn(definition) {
        module_prefix_finding(prefix, definition)
      })
    }
  }
}

fn module_last_segment(name: String) -> String {
  list.fold(string.split(name, "/"), "", fn(_, segment) { segment })
}

fn module_prefix_finding(
  prefix: String,
  definition: glance.Definition(glance.Function),
) -> Result(Finding, Nil) {
  let function = definition.definition
  case should_flag_module_prefix(prefix, definition.attributes, function.name) {
    False -> Error(Nil)
    True ->
      Ok(Finding(
        span: function.location,
        message: module_prefix_message(prefix),
      ))
  }
}

fn should_flag_module_prefix(
  prefix: String,
  attributes: List(glance.Attribute),
  name: String,
) -> Bool {
  case string.starts_with(name, prefix <> "_") {
    False -> False
    True -> name != "main" && !has_external_attribute(attributes)
  }
}

fn has_external_attribute(attributes: List(glance.Attribute)) -> Bool {
  list.any(attributes, fn(attribute) { attribute.name == "external" })
}

fn module_prefix_message(prefix: String) -> String {
  "the function name repeats the module segment " <> prefix
}

fn find_walker_nested_case_spans(ast: Module) -> List(Span) {
  walker.find_nested_case_spans(ast)
}

fn nested_case_finding(span: Span) -> Finding {
  Finding(
    span: span,
    message: "case nested inside case, factor it into a helper",
  )
}

fn nil_body_finding(discard: walker.ErrorDiscard) -> Result(Finding, Nil) {
  case discard {
    walker.NilBodyDiscard(span) ->
      Ok(Finding(
        span: span,
        message: "Error payload discarded into a Nil body, the failure is swallowed: bind the reason or return it",
      ))
    walker.ReasonDiscard(_) -> Error(Nil)
  }
}

fn reason_discard_finding(
  discard: walker.ErrorDiscard,
) -> Result(Finding, Nil) {
  case discard {
    walker.ReasonDiscard(span) ->
      Ok(Finding(
        span: span,
        message: "Error payload discarded while recovering: bind it or pass the reason up",
      ))
    walker.NilBodyDiscard(_) -> Error(Nil)
  }
}

fn offenses_for_rule(rule: Rule, snapshot: ModuleSnapshot) -> List(Offense) {
  findings_to_offenses(rule.check(snapshot), rule, snapshot.path)
}

fn findings_to_offenses(
  findings: List(Finding),
  rule: Rule,
  path: String,
) -> List(Offense) {
  case findings {
    [] -> []
    [finding, ..rest] ->
      list.append(
        [offense_from_finding(finding, rule, path)],
        findings_to_offenses(rest, rule, path),
      )
  }
}

fn offense_from_finding(finding: Finding, rule: Rule, path: String) -> Offense {
  Offense(
    path: path,
    rule: rule.name,
    severity: rule.default_severity,
    span: finding.span,
    message: finding.message,
  )
}

fn find_position_in_lines(
  lines: List(String),
  byte: Int,
  line: Int,
  acc: Int,
) -> #(Int, Int) {
  case lines {
    [] -> #(line, byte - acc + 1)
    [first, ..rest] -> position_in_first_line(first, rest, byte, line, acc)
  }
}

fn position_in_first_line(
  first: String,
  rest: List(String),
  byte: Int,
  line: Int,
  acc: Int,
) -> #(Int, Int) {
  // Line boundaries and the line prefix are found by bytes. The column
  // counts graphemes in the prefix, the product decision of the position
  // contract.
  let line_bytes = byte.count_utf8_bytes(first)
  case byte <= acc + line_bytes {
    True -> #(line, count_graphemes_in_line_prefix(first, byte - acc) + 1)
    False -> find_position_in_lines(rest, byte, line + 1, acc + line_bytes + 1)
  }
}

fn count_graphemes_in_line_prefix(line: String, prefix_bytes: Int) -> Int {
  string.length(byte.slice_utf8(line, 0, prefix_bytes))
}

/// The result of linting one file: the source it was read from, so the
/// reporter can derive positions, and the offenses the rules found.
pub type LintReport {
  LintReport(source: String, offenses: List(Offense))
}

/// The default rule set, in order. The names double as the rule names the
/// nolint scanner accepts.
pub fn default_rules() -> List(Rule) {
  [
    no_nested_case(),
    no_error_discard(),
    no_error_reason_discard(),
    no_module_prefix(),
  ]
}

/// Reads one file, parses it, and runs the default rule set over it with
/// nolint suppressions applied. The module name comes from the path, the
/// kind from its place in the project: files under test/ are tests,
/// everything else is source.
pub fn lint_file(
  path: String,
) -> Result(LintReport, DreamError(StandardsError)) {
  lint_file_with(path, default_rules())
}

/// Reads one file, parses it, and runs the given rules over it with nolint
/// suppressions applied. The default path is both the file read and the
/// snapshot's path.
pub fn lint_file_with(
  path: String,
  rules: List(Rule),
) -> Result(LintReport, DreamError(StandardsError)) {
  lint_file_at(path, path, rules)
}

/// Reads one file, parses it, and runs the given rules over it with nolint
/// suppressions applied. The path read from and the path the snapshot
/// carries can differ: the CLI reads the file where the target named it and
/// gives the snapshot the path relative to the repo root, so the module kind
/// and the offense paths follow the package, not the command line.
pub fn lint_file_at(
  read_path: String,
  snapshot_path: String,
  rules: List(Rule),
) -> Result(LintReport, DreamError(StandardsError)) {
  use source <- result.try(read_file(read_path))
  use ast <- result.try(parse_file(read_path, source))
  let snapshot =
    ModuleSnapshot(
      path: snapshot_path,
      name: module_name_from_path(snapshot_path),
      kind: module_kind_from_path(snapshot_path),
      source: source,
      ast: ast,
    )
  let offenses =
    apply_suppressions(source, snapshot_path, run_rules(rules, snapshot), rules)
  Ok(LintReport(source: source, offenses: offenses))
}

/// Apply the nolint suppressions to the offenses from one file. A trailing
/// suppression removes the offenses whose span starts on the comment's line
/// and whose rule matches. A stale suppression — one whose rule ran and
/// found nothing there — becomes an offense of its own under the rule name
/// nolint. A suppression for a rule that did not run, turned off by the
/// config or excluded for the file, is inert: the directive is honest, the
/// rule was never invited, and nothing is reported. A dishonest directive,
/// an unknown rule, a missing reason, or a duplicate, is an offense.
pub fn apply_suppressions(
  source: String,
  path: String,
  offenses: List(Offense),
  ran_rules: List(Rule),
) -> List(Offense) {
  let ran_names = list.map(ran_rules, fn(rule) { rule.name })
  let scan = nolint.scan(source, scan_rule_names(ran_names))
  let surviving =
    list.filter(offenses, fn(offense) {
      !offense_is_suppressed(source, offense, scan.suppressions)
    })
  let stale =
    list.filter(scan.suppressions, fn(suppression) {
      list.contains(ran_names, suppression.rule)
      && !list.any(offenses, fn(offense) {
        offense_matches_suppression(source, offense, suppression)
      })
    })
  list.append(
    surviving,
    list.append(
      list.map(stale, stale_suppression_offense(path)),
      list.map(scan.problems, suppression_problem_offense(path)),
    ),
  )
}

/// The rule names the nolint scanner accepts: the default rule set plus the
/// rules that actually ran. A host rule is a valid suppression target even
/// though the defaults do not know it, and a default rule that did not run
/// stays a valid name, so its directive is inert rather than unknown.
fn scan_rule_names(ran_names: List(String)) -> List(String) {
  let defaults = list.map(default_rules(), fn(rule) { rule.name })
  list.fold(ran_names, defaults, fn(acc, name) {
    case list.contains(acc, name) {
      True -> acc
      False -> list.append(acc, [name])
    }
  })
}

fn offense_is_suppressed(
  source: String,
  offense: Offense,
  suppressions: List(nolint.Suppression),
) -> Bool {
  list.any(suppressions, fn(suppression) {
    offense_matches_suppression(source, offense, suppression)
  })
}

/// A suppression matches an offense when the rule is the same and the
/// offense's span starts on the suppression's line. Trailing scope only:
/// the comment and the code share a line.
fn offense_matches_suppression(
  source: String,
  offense: Offense,
  suppression: nolint.Suppression,
) -> Bool {
  offense.rule == suppression.rule
  && span_starts_on_line(source, offense.span, suppression.line)
}

fn span_starts_on_line(source: String, span: Span, line: Int) -> Bool {
  let #(offense_line, _) = convert_byte_to_position(source, span.start)
  offense_line == line
}

fn stale_suppression_offense(
  path: String,
) -> fn(nolint.Suppression) -> Offense {
  fn(suppression: nolint.Suppression) {
    Offense(
      path: path,
      rule: "nolint",
      severity: severity.Error,
      span: Span(start: suppression.byte, end: suppression.byte),
      message: "stale nolint suppression, no "
        <> suppression.rule
        <> " offense starts on line "
        <> int.to_string(suppression.line),
    )
  }
}

fn suppression_problem_offense(path: String) -> fn(nolint.Problem) -> Offense {
  fn(problem: nolint.Problem) {
    Offense(
      path: path,
      rule: "nolint",
      severity: severity.Error,
      span: Span(start: problem.byte, end: problem.byte),
      message: problem.message,
    )
  }
}

/// The human report for one file: one line per offense, with the derived
/// line and grapheme column, then the summary.
pub fn format_offense_report(
  source: String,
  offenses: List(Offense),
) -> String {
  case offenses {
    [] -> "no offenses"
    _ ->
      string.join(
        list.append(
          list.map(offenses, fn(offense_item) {
            format_offense(source, offense_item)
          }),
          [summary_line(offenses)],
        ),
        "\n",
      )
  }
}

fn format_offense(source: String, offense: Offense) -> String {
  let #(line, column) = convert_byte_to_position(source, offense.span.start)
  offense.path
  <> ":"
  <> int.to_string(line)
  <> ":"
  <> int.to_string(column)
  <> ": ["
  <> offense.rule
  <> "] "
  <> offense.message
}

fn summary_line(offenses: List(Offense)) -> String {
  int.to_string(list.length(offenses)) <> " offense(s)"
}

fn module_name_from_path(path: String) -> String {
  case string.ends_with(path, ".gleam") {
    True -> byte.slice_utf8(path, 0, byte.count_utf8_bytes(path) - 6)
    False -> path
  }
}

fn module_kind_from_path(path: String) -> ModuleKind {
  case list.any(string.split(path, "/"), fn(segment) { segment == "test" }) {
    True -> Test
    False -> Source
  }
}

fn read_file(path: String) -> Result(String, DreamError(StandardsError)) {
  case simplifile.read(path) {
    Ok(source) -> Ok(source)
    Error(cause) ->
      Error(
        to_dream_error(FileUnreadable(path: path, detail: string.inspect(cause))),
      )
  }
}

fn parse_file(
  path: String,
  source: String,
) -> Result(Module, DreamError(StandardsError)) {
  case glance.module(source) {
    Ok(ast) -> Ok(ast)
    Error(cause) ->
      Error(
        to_dream_error(SourceUnparseable(
          path: path,
          detail: string.inspect(cause),
        )),
      )
  }
}

/// The process entrypoint, in Erlang: it reads the plain arguments, calls
/// the CLI, prints the output, and halts with the exit code the run
/// decided. Keeping it here means `gleam run -m dream_standards` is the
/// tool, and the halt is the only place the exit code leaves the system.
@external(erlang, "dream_standards_main", "main")
pub fn main() -> Nil
