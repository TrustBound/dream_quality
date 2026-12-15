//// The dream_standards engine: snapshots, rules, the runner, and the
//// reporting helpers. Rules are Gleam values, records of metadata plus a
//// check function. The runner composes them over module snapshots.

import dream_errors.{type Error as DreamError, Failed, Invalid, Unavailable}
import dream_standards/severity.{type Severity}
import glance.{type Module, type Span}
import gleam/int
import gleam/io
import gleam/list
import gleam/option.{None, Some}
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

/// The Lint.NoNestedCase rule. A case inside a case clause body is factored
/// into a helper function.
pub fn no_nested_case() -> Rule {
  Rule(
    name: "Lint.NoNestedCase",
    department: "Lint",
    description: "Factor a nested case into a helper function.",
    standards_url: "https://github.com/TrustBound/dream/blob/release/3.0.0/docs/reference/design-principles.md",
    default_severity: severity.Error,
    check: check_no_nested_case,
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

/// Derive a 1-based line and column from a byte offset, for reporting.
pub fn convert_byte_to_position(source: String, byte: Int) -> #(Int, Int) {
  find_position_in_lines(string.split(source, "\n"), byte, 1, 0)
}

fn check_no_nested_case(snapshot: ModuleSnapshot) -> List(Finding) {
  snapshot.ast.functions
  |> list.flat_map(find_definition_case_spans)
  |> list.map(nested_case_finding)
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

fn find_definition_case_spans(
  definition: glance.Definition(glance.Function),
) -> List(Span) {
  find_case_anchors(definition.definition.body)
}

fn nested_case_finding(span: Span) -> Finding {
  Finding(
    span: span,
    message: "case nested inside case, factor it into a helper",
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
    [first, ..rest] -> {
      let len = string.length(first)
      case byte <= acc + len {
        True -> #(line, byte - acc + 1)
        False -> find_position_in_lines(rest, byte, line + 1, acc + len + 1)
      }
    }
  }
}

fn find_case_anchors(statements: List(glance.Statement)) -> List(Span) {
  list.flat_map(statements, find_statement_anchor_spans)
}

fn find_statement_anchor_spans(statement: glance.Statement) -> List(Span) {
  case statement {
    glance.Expression(expr) -> find_nested_cases(expr)
    _ -> []
  }
}

fn find_nested_cases(expr: glance.Expression) -> List(Span) {
  case expr {
    glance.Case(_, _, clauses) -> list.flat_map(clauses, find_clause_body_spans)
    _ -> find_case_spans(expr)
  }
}

fn find_clause_body_spans(clause: glance.Clause) -> List(Span) {
  find_case_spans(clause.body)
}

fn find_case_spans(expr: glance.Expression) -> List(Span) {
  case expr {
    glance.Case(_, _, clauses) ->
      list.append(
        [expr.location],
        list.flat_map(clauses, find_clause_body_spans),
      )
    glance.Block(_, statements) ->
      list.flat_map(statements, find_statement_case_spans)
    glance.Fn(_, _, _, body) -> list.flat_map(body, find_statement_case_spans)
    glance.Call(_, _, args) -> list.flat_map(args, find_call_argument_spans)
    glance.Tuple(_, elements) -> list.flat_map(elements, find_case_spans)
    glance.List(_, elements, _) -> list.flat_map(elements, find_case_spans)
    glance.BinaryOperator(_, _, left, right) ->
      list.append(find_case_spans(left), find_case_spans(right))
    glance.FieldAccess(_, container, _) -> find_case_spans(container)
    glance.RecordUpdate(_, _, _, record, fields) ->
      list.append(
        find_case_spans(record),
        list.flat_map(fields, find_record_update_field_spans),
      )
    _ -> []
  }
}

fn find_call_argument_spans(
  field: glance.Field(glance.Expression),
) -> List(Span) {
  list.flat_map(find_field_expressions(field), find_case_spans)
}

fn find_field_expressions(
  field: glance.Field(glance.Expression),
) -> List(glance.Expression) {
  case field {
    glance.LabelledField(_, _, item) -> [item]
    glance.ShorthandField(_, _) -> []
    glance.UnlabelledField(item) -> [item]
  }
}

fn find_record_update_field_spans(
  field: glance.RecordUpdateField(glance.Expression),
) -> List(Span) {
  case field.item {
    Some(expr) -> find_case_spans(expr)
    None -> []
  }
}

fn find_statement_case_spans(statement: glance.Statement) -> List(Span) {
  case statement {
    glance.Expression(expr) -> find_case_spans(expr)
    glance.Assignment(_, _, _, _, value) -> find_case_spans(value)
    glance.Assert(_, expr, _) -> find_case_spans(expr)
    glance.Use(_, _, expr) -> find_case_spans(expr)
  }
}

pub fn main() -> Result(Nil, DreamError(StandardsError)) {
  use source <- result.try(read_source("nested.gleam"))
  run_rules_on_source(source)
}

fn read_source(path: String) -> Result(String, DreamError(StandardsError)) {
  case simplifile.read(path) {
    Ok(source) -> Ok(source)
    Error(cause) ->
      Error(
        to_dream_error(FileUnreadable(path: path, detail: string.inspect(cause))),
      )
  }
}

fn run_rules_on_source(
  source: String,
) -> Result(Nil, DreamError(StandardsError)) {
  use ast <- result.try(parse_source("nested.gleam", source))
  let snapshot =
    ModuleSnapshot(
      path: "nested.gleam",
      name: "nested",
      kind: Source,
      source: source,
      ast: ast,
    )
  let offenses = run_rules([no_nested_case()], snapshot)
  io.println(
    "parsed OK, functions: " <> int.to_string(list.length(ast.functions)),
  )
  io.println("offenses: " <> int.to_string(list.length(offenses)))
  report_first_offense(source, offenses)
  Ok(Nil)
}

fn parse_source(
  path: String,
  source: String,
) -> Result(glance.Module, DreamError(StandardsError)) {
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

fn report_first_offense(source: String, offenses: List(Offense)) -> Nil {
  case offenses {
    [] -> io.println("no offenses")
    [offense, ..] -> {
      let #(line, column) = convert_byte_to_position(source, offense.span.start)
      io.println(
        "first offense span bytes "
        <> int.to_string(offense.span.start)
        <> "-"
        <> int.to_string(offense.span.end)
        <> " -> line "
        <> int.to_string(line)
        <> " col "
        <> int.to_string(column),
      )
    }
  }
}
