//// Walks a glance module once and finds every `case` expression, with the
//// context that the rules need.
////
//// Rules read the case sites instead of writing their own recursion. A
//// site is nested when the case sits inside another case: in a clause
//// body, a clause guard, or a case subject. Crossing into an anonymous
//// function does not reset that: a case inside a callback inside a clause
//// is still nested, which is the Dream standard's intent.

import glance.{
  type Clause, type Expression, type Field, type Module, type Pattern, type Span,
  type Statement,
}
import gleam/list
import gleam/option.{type Option, None, Some}

/// One `case` expression: where it is, its clauses, and its depth: 1 for a
/// case inside no other case, 2 for a case inside one, and so on.
pub type CaseSite {
  CaseSite(span: Span, clauses: List(Clause), depth: Int)
}

/// One Error discard the two error rules tell apart. The span is the Error
/// pattern's own location.
pub type ErrorDiscard {
  /// `Error(_) -> Nil`: an unbound payload and a Nil body. The clause
  /// discards the reason entirely.
  NilBodyDiscard(span: Span)
  /// `Error(_)` with a value body, or `Error(_reason)` with any body: the
  /// clause recovers while the reason never reaches the body.
  ReasonDiscard(span: Span)
}

/// Every `case` in the module's functions and constants, in source order.
pub fn walk_case_sites(module: Module) -> List(CaseSite) {
  list.append(
    walk_functions(module.functions),
    walk_constants(module.constants),
  )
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

/// Every `Error` pattern whose payload is an unbound discard, `Error(_)` or
/// `Error(_reason)`, in the clauses of the case sites. Patterns are found at
/// any depth: tuple patterns, list patterns, as patterns, and nested
/// variants. The clause body decides which of the two kinds a discard is.
pub fn get_error_discards(sites: List(CaseSite)) -> List(ErrorDiscard) {
  case sites {
    [] -> []
    [site, ..rest] ->
      list.append(get_clause_discards(site.clauses), get_error_discards(rest))
  }
}

fn walk_functions(
  functions: List(glance.Definition(glance.Function)),
) -> List(CaseSite) {
  case functions {
    [] -> []
    [first, ..rest] ->
      list.append(
        walk_statements(first.definition.body, 0),
        walk_functions(rest),
      )
  }
}

fn walk_constants(
  constants: List(glance.Definition(glance.Constant)),
) -> List(CaseSite) {
  case constants {
    [] -> []
    [first, ..rest] ->
      list.append(
        walk_expression(first.definition.value, 0),
        walk_constants(rest),
      )
  }
}

fn walk_statements(statements: List(Statement), depth: Int) -> List(CaseSite) {
  case statements {
    [] -> []
    [first, ..rest] ->
      list.append(walk_statement(first, depth), walk_statements(rest, depth))
  }
}

fn walk_statement(statement: Statement, depth: Int) -> List(CaseSite) {
  case statement {
    glance.Use(function:, ..) -> walk_expression(function, depth)
    glance.Assignment(value:, ..) -> walk_expression(value, depth)
    glance.Assert(expression:, ..) -> walk_expression(expression, depth)
    glance.Expression(expression) -> walk_expression(expression, depth)
  }
}

fn walk_expression(expression: Expression, depth: Int) -> List(CaseSite) {
  case expression {
    // Subjects and clauses are part of the case machinery: a case found in
    // either sits inside a case, whatever context the outer case came from.
    // That is what makes `case case x { ... } { ... }` report the inner case
    // even at the top of a function.
    glance.Case(location, subjects, clauses) -> [
      CaseSite(span: location, clauses: clauses, depth: depth + 1),
      ..list.append(
        walk_expressions(subjects, depth + 1),
        walk_clauses(clauses, depth + 1),
      )
    ]
    glance.Fn(body:, ..) -> walk_statements(body, depth)
    glance.Block(statements:, ..) -> walk_statements(statements, depth)
    glance.Int(..)
    | glance.Float(..)
    | glance.String(..)
    | glance.Variable(..) -> []
    glance.NegateInt(value:, ..) | glance.NegateBool(value:, ..) ->
      walk_expression(value, depth)
    glance.Panic(message:, ..) | glance.Todo(message:, ..) ->
      walk_optional_expression(message, depth)
    glance.Tuple(elements:, ..) -> walk_expressions(elements, depth)
    glance.List(elements:, rest:, ..) ->
      list.append(
        walk_expressions(elements, depth),
        walk_optional_expression(rest, depth),
      )
    glance.RecordUpdate(record:, fields:, ..) ->
      list.append(
        walk_expression(record, depth),
        walk_expressions(list.filter_map(fields, get_update_item), depth),
      )
    glance.FieldAccess(container:, ..) -> walk_expression(container, depth)
    glance.Call(function:, arguments:, ..) ->
      list.append(
        walk_expression(function, depth),
        walk_expressions(list.filter_map(arguments, get_field_item), depth),
      )
    glance.TupleIndex(tuple:, ..) -> walk_expression(tuple, depth)
    glance.FnCapture(function:, arguments_before:, arguments_after:, ..) ->
      walk_expressions(
        [
          function,
          ..list.filter_map(
            list.append(arguments_before, arguments_after),
            get_field_item,
          )
        ],
        depth,
      )
    glance.BitString(segments:, ..) ->
      walk_expressions(list.flat_map(segments, get_segment_expressions), depth)
    glance.BinaryOperator(left:, right:, ..) ->
      walk_expressions([left, right], depth)
    glance.Echo(expression:, message:, ..) ->
      list.append(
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
      list.append(walk_expression(first, depth), walk_expressions(rest, depth))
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
      list.flatten([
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
    glance.LabelledField(item:, ..) | glance.UnlabelledField(item) -> Ok(item)
    glance.ShorthandField(..) -> Error(Nil)
  }
}

fn get_update_item(
  field: glance.RecordUpdateField(Expression),
) -> Result(Expression, Nil) {
  option.to_result(field.item, Nil)
}

/// A bit string segment's value and the expression of its size option, the
/// only option that carries one.
fn get_segment_expressions(
  segment: #(Expression, List(glance.BitStringSegmentOption(Expression))),
) -> List(Expression) {
  let #(value, options) = segment
  [value, ..list.filter_map(options, get_size_expression)]
}

fn get_size_expression(
  option: glance.BitStringSegmentOption(Expression),
) -> Result(Expression, Nil) {
  case option {
    glance.SizeValueOption(value) -> Ok(value)
    _ -> Error(Nil)
  }
}

fn get_clause_discards(clauses: List(Clause)) -> List(ErrorDiscard) {
  case clauses {
    [] -> []
    [first, ..rest] ->
      list.append(
        walk_pattern_discards(list.flatten(first.patterns), first.body),
        get_clause_discards(rest),
      )
  }
}

fn walk_pattern_discards(
  patterns: List(Pattern),
  body: Expression,
) -> List(ErrorDiscard) {
  case patterns {
    [] -> []
    [first, ..rest] ->
      list.append(walk_pattern(first, body), walk_pattern_discards(rest, body))
  }
}

fn walk_pattern(pattern: Pattern, body: Expression) -> List(ErrorDiscard) {
  case pattern {
    glance.PatternVariant(location:, constructor:, arguments:, ..) ->
      list.append(
        get_own_discard(location, constructor, arguments, body),
        walk_pattern_discards(list.filter_map(arguments, get_field_item), body),
      )
    glance.PatternTuple(elements:, ..) -> walk_pattern_discards(elements, body)
    glance.PatternList(elements:, tail:, ..) ->
      walk_pattern_discards(list.append(elements, option.values([tail])), body)
    glance.PatternAssignment(pattern:, ..) -> walk_pattern(pattern, body)
    glance.PatternBitString(segments:, ..) ->
      walk_pattern_discards(list.map(segments, get_segment_pattern), body)
    glance.PatternConcatenate(..)
    | glance.PatternInt(..)
    | glance.PatternFloat(..)
    | glance.PatternString(..)
    | glance.PatternDiscard(..)
    | glance.PatternVariable(..) -> []
  }
}

fn get_segment_pattern(
  segment: #(Pattern, List(glance.BitStringSegmentOption(glance.BitArraySize))),
) -> Pattern {
  segment.0
}

/// An Error pattern reports its own span when its single payload is a
/// discard, `_` or `_reason`: the reason never reaches the body. The clause
/// body decides the kind.
fn get_own_discard(
  location location: Span,
  constructor constructor: String,
  arguments arguments: List(Field(Pattern)),
  body body: Expression,
) -> List(ErrorDiscard) {
  case constructor, arguments {
    "Error", [glance.UnlabelledField(glance.PatternDiscard(..))]
    | "Error", [glance.LabelledField(item: glance.PatternDiscard(..), ..)]
    -> [get_error_discard_kind(location, body)]
    _, _ -> []
  }
}

/// The clause body decides the kind: a Nil body is the total discard,
/// `Error(_) -> Nil`, the failure swallowed whole; any other body recovers
/// with a value while the reason never reaches it. `Nil` parses as a
/// variable named "Nil".
fn get_error_discard_kind(location: Span, body: Expression) -> ErrorDiscard {
  case body {
    glance.Variable(name: "Nil", ..) -> NilBodyDiscard(span: location)
    _ -> ReasonDiscard(span: location)
  }
}
