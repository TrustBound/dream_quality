//// Walks a glance module once and finds every `case` expression, with the
//// context that the rules need.
////
//// Rules read the case sites instead of writing their own recursion. A
//// site is nested when the case sits inside another case: in a clause
//// body, a clause guard, or a case subject. Crossing into an anonymous
//// function does not reset that: a case inside a callback inside a clause
//// is still nested, which is the Dream standard's intent.

import glance.{
  type BitArraySize, type BitStringSegmentOption, type Clause, type Constant,
  type CustomType, type Definition, type Expression, type Field, type Function,
  type Import, type Module, type Pattern, type RecordUpdateField, type Span,
  type Statement, type UnqualifiedImport, type Variant, Assert, Assignment,
  BinaryOperator, BitString, Block, Call, Case, Echo, Expression, FieldAccess,
  Float, Fn, FnCapture, Int, LabelledField, List, NegateBool, NegateInt, Panic,
  PatternAssignment, PatternBitString, PatternConcatenate, PatternDiscard,
  PatternFloat, PatternInt, PatternList, PatternString, PatternTuple,
  PatternVariable, PatternVariant, Pipe, RecordUpdate, ShorthandField,
  SizeValueOption, String, Todo, Tuple, TupleIndex, UnlabelledField, Use,
  Variable,
}
import gleam/list.{
  all, any, append, contains, filter_map, flat_map, flatten, map, zip,
}
import gleam/option.{type Option, None, Some, to_result, unwrap, values}
import gleam/result.{is_ok}
import gleam/string.{lowercase}

/// One `case` expression: where it is, what it matches on, its clauses,
/// and its depth: 1 for a case inside no other case, 2 for a case inside
/// one, and so on.
pub type CaseSite {
  CaseSite(
    span: Span,
    subjects: List(Expression),
    clauses: List(Clause),
    depth: Int,
  )
}

/// Every `case` in the module's functions and constants, in source order.
pub fn walk_case_sites(module: Module) -> List(CaseSite) {
  append(walk_functions(module.functions), walk_constants(module.constants))
}

/// The span of every case deeper than `max_depth`.
pub fn get_nested_case_spans(
  sites: List(CaseSite),
  max_depth: Int,
) -> List(Span) {
  case sites {
    [] -> []
    [CaseSite(span:, depth:, ..), ..rest] if depth > max_depth -> [
      span,
      ..get_nested_case_spans(rest, max_depth)
    ]
    [_, ..rest] -> get_nested_case_spans(rest, max_depth)
  }
}

/// The span of each pattern that drops the reason of an `Error`, in a
/// `case` directly on a function call. Two forms drop it:
///
/// - `Error(_)` or `Error(_reason)`, also inside a tuple, a list or another
///   constructor. A pattern under `as` keeps the whole value, so it keeps
///   the reason.
/// - `_` or `_name` in a `case` on one call, when every other pattern is
///   `Ok(..)`. Then each `Error` comes to the `_`.
///
/// The value of a call has no name, so nothing else can keep its reason.
/// A module that has its own `Error` or `Ok` constructor, or imports one,
/// gets no report for that constructor: the pattern may not be a `Result`.
pub fn get_dropped_reason_spans(module: Module) -> List(Span) {
  let hidden = get_hidden_constructors(module)
  walk_case_sites(module)
  |> flat_map(get_site_dropped_reasons(_, hidden))
}

fn walk_functions(functions: List(Definition(Function))) -> List(CaseSite) {
  case functions {
    [] -> []
    [first, ..rest] ->
      append(walk_statements(first.definition.body, 0), walk_functions(rest))
  }
}

fn walk_constants(constants: List(Definition(Constant))) -> List(CaseSite) {
  case constants {
    [] -> []
    [first, ..rest] ->
      append(walk_expression(first.definition.value, 0), walk_constants(rest))
  }
}

fn walk_statements(statements: List(Statement), depth: Int) -> List(CaseSite) {
  case statements {
    [] -> []
    [first, ..rest] ->
      append(walk_statement(first, depth), walk_statements(rest, depth))
  }
}

fn walk_statement(statement: Statement, depth: Int) -> List(CaseSite) {
  case statement {
    Use(function:, ..) -> walk_expression(function, depth)
    Assignment(value:, ..) -> walk_expression(value, depth)
    Assert(expression:, ..) -> walk_expression(expression, depth)
    Expression(expression) -> walk_expression(expression, depth)
  }
}

fn walk_expression(expression: Expression, depth: Int) -> List(CaseSite) {
  case expression {
    // Subjects and clauses are part of the case machinery: a case found in
    // either sits inside a case, whatever context the outer case came from.
    // That is what makes `case case x { ... } { ... }` report the inner case
    // even at the top of a function.
    Case(location, subjects, clauses) -> [
      CaseSite(
        span: location,
        subjects: subjects,
        clauses: clauses,
        depth: depth + 1,
      ),
      ..append(
        walk_expressions(subjects, depth + 1),
        walk_clauses(clauses, depth + 1),
      )
    ]
    Fn(body:, ..) -> walk_statements(body, depth)
    Block(statements:, ..) -> walk_statements(statements, depth)
    Int(..) | Float(..) | String(..) | Variable(..) -> []
    NegateInt(value:, ..) | NegateBool(value:, ..) ->
      walk_expression(value, depth)
    Panic(message:, ..) | Todo(message:, ..) ->
      walk_optional_expression(message, depth)
    Tuple(elements:, ..) -> walk_expressions(elements, depth)
    List(elements:, rest:, ..) ->
      append(
        walk_expressions(elements, depth),
        walk_optional_expression(rest, depth),
      )
    RecordUpdate(record:, fields:, ..) ->
      append(
        walk_expression(record, depth),
        walk_expressions(filter_map(fields, get_update_item), depth),
      )
    FieldAccess(container:, ..) -> walk_expression(container, depth)
    Call(function:, arguments:, ..) ->
      append(
        walk_expression(function, depth),
        walk_expressions(filter_map(arguments, get_field_item), depth),
      )
    TupleIndex(tuple:, ..) -> walk_expression(tuple, depth)
    FnCapture(function:, arguments_before:, arguments_after:, ..) ->
      walk_expressions(
        [
          function,
          ..filter_map(
            append(arguments_before, arguments_after),
            get_field_item,
          )
        ],
        depth,
      )
    BitString(segments:, ..) ->
      walk_expressions(flat_map(segments, get_segment_expressions), depth)
    BinaryOperator(left:, right:, ..) -> walk_expressions([left, right], depth)
    Echo(expression:, message:, ..) ->
      append(
        walk_optional_expression(expression, depth),
        walk_optional_expression(message, depth),
      )
  }
}

fn walk_expressions(
  expressions: List(Expression),
  depth: Int,
) -> List(CaseSite) {
  case expressions {
    [] -> []
    [first, ..rest] ->
      append(walk_expression(first, depth), walk_expressions(rest, depth))
  }
}

fn walk_optional_expression(
  expression: Option(Expression),
  depth: Int,
) -> List(CaseSite) {
  case expression {
    Some(value) -> walk_expression(value, depth)
    None -> []
  }
}

/// The guard and the body are inside the clause, so a case in either is
/// one level deeper than the clause's case.
fn walk_clauses(clauses: List(Clause), depth: Int) -> List(CaseSite) {
  case clauses {
    [] -> []
    [first, ..rest] ->
      flatten([
        walk_optional_expression(first.guard, depth),
        walk_expression(first.body, depth),
        walk_clauses(rest, depth),
      ])
  }
}

/// The value of a labelled or unlabelled field; a shorthand field holds no
/// expression of its own.
fn get_field_item(field: Field(item)) -> Result(item, Nil) {
  case field {
    LabelledField(item:, ..) | UnlabelledField(item) -> Ok(item)
    ShorthandField(..) -> Error(Nil)
  }
}

fn get_update_item(
  field: RecordUpdateField(Expression),
) -> Result(Expression, Nil) {
  to_result(field.item, Nil)
}

/// A bit string segment's value and the expression of its size option, the
/// only option that carries one.
fn get_segment_expressions(
  segment: #(Expression, List(BitStringSegmentOption(Expression))),
) -> List(Expression) {
  let #(value, options) = segment
  [value, ..filter_map(options, get_size_expression)]
}

fn get_size_expression(
  option: BitStringSegmentOption(Expression),
) -> Result(Expression, Nil) {
  case option {
    SizeValueOption(value) -> Ok(value)
    _ -> Error(Nil)
  }
}

/// The constructors that the module declares or imports without a module
/// name. Such a name hides the constructor of the prelude.
fn get_hidden_constructors(module: Module) -> List(String) {
  append(
    flat_map(module.custom_types, get_variant_names),
    flat_map(module.imports, get_imported_value_names),
  )
}

fn get_variant_names(definition: Definition(CustomType)) -> List(String) {
  map(definition.definition.variants, get_variant_name)
}

fn get_variant_name(variant: Variant) -> String {
  variant.name
}

fn get_imported_value_names(definition: Definition(Import)) -> List(String) {
  map(definition.definition.unqualified_values, get_imported_value_name)
}

/// `import a.{Error as Failure}` binds `Failure`, so the alias is the name
/// that the module sees.
fn get_imported_value_name(value: UnqualifiedImport) -> String {
  unwrap(value.alias, value.name)
}

fn get_site_dropped_reasons(
  site: CaseSite,
  hidden: List(String),
) -> List(Span) {
  append(get_error_drops(site, hidden), get_catch_all_drops(site, hidden))
}

fn get_error_drops(site: CaseSite, hidden: List(String)) -> List(Span) {
  let on_call = map(site.subjects, is_function_call)
  case contains(hidden, "Error") {
    True -> []
    False -> flat_map(site.clauses, get_clause_error_drops(_, on_call))
  }
}

fn get_clause_error_drops(clause: Clause, on_call: List(Bool)) -> List(Span) {
  flat_map(clause.patterns, get_alternative_error_drops(_, on_call))
}

/// One alternative has one pattern for each subject. Only the patterns of
/// a subject that is a call count.
fn get_alternative_error_drops(
  patterns: List(Pattern),
  on_call: List(Bool),
) -> List(Span) {
  zip(patterns, on_call)
  |> filter_map(get_called_pattern)
  |> walk_error_drops
}

fn get_called_pattern(pair: #(Pattern, Bool)) -> Result(Pattern, Nil) {
  case pair {
    #(pattern, True) -> Ok(pattern)
    #(_, False) -> Error(Nil)
  }
}

fn walk_error_drops(patterns: List(Pattern)) -> List(Span) {
  case patterns {
    [] -> []
    [first, ..rest] -> append(walk_error_drop(first), walk_error_drops(rest))
  }
}

fn walk_error_drop(pattern: Pattern) -> List(Span) {
  case pattern {
    PatternVariant(
      location:,
      module: None,
      constructor: "Error",
      arguments: [UnlabelledField(PatternDiscard(..))],
      ..,
    ) -> [location]
    PatternVariant(arguments:, ..) ->
      walk_error_drops(filter_map(arguments, get_field_item))
    PatternTuple(elements:, ..) -> walk_error_drops(elements)
    PatternList(elements:, tail:, ..) ->
      walk_error_drops(append(elements, values([tail])))
    PatternBitString(segments:, ..) ->
      walk_error_drops(map(segments, get_segment_pattern))
    PatternAssignment(..)
    | PatternConcatenate(..)
    | PatternInt(..)
    | PatternFloat(..)
    | PatternString(..)
    | PatternDiscard(..)
    | PatternVariable(..) -> []
  }
}

fn get_segment_pattern(
  segment: #(Pattern, List(BitStringSegmentOption(BitArraySize))),
) -> Pattern {
  segment.0
}

/// The `_` form needs one subject: with more, a `_` can stand for a
/// subject that is not the call.
fn get_catch_all_drops(site: CaseSite, hidden: List(String)) -> List(Span) {
  case site.subjects, contains(hidden, "Ok") {
    [subject], False ->
      get_catch_all_spans(
        on_call: is_function_call(subject),
        patterns: flatten(flat_map(site.clauses, get_patterns)),
      )
    _, _ -> []
  }
}

fn get_patterns(clause: Clause) -> List(List(Pattern)) {
  clause.patterns
}

/// Each step makes one choice: the subject is a call, every pattern is
/// `Ok(..)` or `_`, and at least one is `Ok(..)`.
fn get_catch_all_spans(
  on_call on_call: Bool,
  patterns patterns: List(Pattern),
) -> List(Span) {
  case on_call {
    True -> get_result_catch_all_spans(patterns)
    False -> []
  }
}

fn get_result_catch_all_spans(patterns: List(Pattern)) -> List(Span) {
  case all(patterns, is_ok_or_discard) {
    True -> get_spans_next_to_ok(patterns)
    False -> []
  }
}

fn get_spans_next_to_ok(patterns: List(Pattern)) -> List(Span) {
  case any(patterns, is_ok_pattern) {
    True -> filter_map(patterns, get_discard_span)
    False -> []
  }
}

fn is_ok_or_discard(pattern: Pattern) -> Bool {
  is_ok_pattern(pattern) || is_ok(get_discard_span(pattern))
}

fn is_ok_pattern(pattern: Pattern) -> Bool {
  case pattern {
    PatternVariant(module: None, constructor: "Ok", ..) -> True
    _ -> False
  }
}

fn get_discard_span(pattern: Pattern) -> Result(Span, Nil) {
  case pattern {
    PatternDiscard(location:, ..) -> Ok(location)
    _ -> Error(Nil)
  }
}

/// A call of a function, also with a pipe. A constructor such as `Ok(x)`
/// makes a value and calls nothing.
fn is_function_call(subject: Expression) -> Bool {
  case subject {
    Call(function:, ..) -> !is_constructor(function)
    BinaryOperator(name: Pipe, right:, ..) -> !is_constructor(right)
    _ -> False
  }
}

/// A constructor name has a capital letter, and the name of a function or
/// a variable has none.
fn is_constructor(function: Expression) -> Bool {
  case function {
    Variable(name:, ..) | FieldAccess(label: name, ..) ->
      lowercase(name) != name
    FnCapture(function:, ..) -> is_constructor(function)
    _ -> False
  }
}
