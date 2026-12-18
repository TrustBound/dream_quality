//// The key of a function for the search of copies: the types of its
//// parameters, its result type and its body, with each parameter in the
//// body written as its place. Two functions with the same key have the same
//// parameter types, the same result type and the same body, and only the
//// names of their parameters can differ.

import dream_quality/internal/syntax/byte.{get_utf8_slice}
import dream_quality/internal/syntax/calls.{is_external}
import dream_quality/internal/syntax/names.{get_assignment_text}
import dream_quality/internal/syntax/tree.{
  get_inner_statements, walk_body_expressions,
}
import glance.{
  type Clause, type Definition, type Expression, type Field, type Function,
  type FunctionParameter, type Pattern, type RecordUpdateField, type Span,
  type Statement, type Type, type UsePattern, Assert, Assignment, Call, Case,
  Expression, FnCapture, LabelledField, PatternAssignment, PatternBitString,
  PatternConcatenate, PatternDiscard, PatternFloat, PatternInt, PatternList,
  PatternString, PatternTuple, PatternVariable, PatternVariant, RecordUpdate,
  ShorthandField, Todo, UnlabelledField, Use,
}
import gleam/int.{sum, to_string}
import gleam/list.{
  append, count, filter, filter_map, first, flat_map, flatten, index_map,
  key_find, last, length, map, try_map,
}
import gleam/option.{is_none, to_result, values}
import gleam/result.{try}
import gleam/string.{join}
import glexer.{type Position, discard_comments, discard_whitespace, lex, new}
import glexer/token.{type Token, Colon, Dot, Name}

/// The shape of a function: the count of its parameters, of the statements
/// of its body, and of the expressions in its body. Two copies have the
/// same shape, so a function with a shape of its own needs no key.
pub type Shape {
  Shape(parameters: Int, statements: Int, expressions: Int)
}

/// What the previous token was, for the choice of the next name: a name
/// after `.` is a field or a function of a module.
type Previous {
  Space
  AfterDot
}

/// The shape of the function, from its syntax tree alone.
pub fn get_shape(definition: Definition(Function)) -> Shape {
  let function = definition.definition
  Shape(
    parameters: length(function.parameters),
    statements: length(function.body),
    expressions: length(walk_body_expressions(function.body)),
  )
}

/// The count of the nodes of the body of a function: each expression, each
/// pattern, each shorthand field such as `total:`, and each `let`, `use`
/// and `assert`, at every level. A name of a parameter is no node, so other
/// names for the parameters give the same count.
pub fn get_node_count(function: Function) -> Int {
  let body = function.body
  let expressions = walk_body_expressions(body)
  let statements = append(body, flat_map(expressions, get_inner_statements))
  let patterns =
    append(
      flat_map(statements, get_statement_patterns),
      flat_map(expressions, get_case_patterns),
    )
  length(expressions)
  + length(filter(statements, is_binding))
  + sum(map(patterns, count_pattern_nodes))
  + sum(map(expressions, count_shorthand_fields))
}

/// The key of the function, when it has a type on each parameter, a result
/// type and a body. A body of only `todo` holds no code yet, so it has no
/// key.
pub fn get_copy_key(
  source: String,
  definition: Definition(Function),
) -> Result(String, Nil) {
  let function = definition.definition
  use <- guard_not_external(definition)
  use <- guard_written(function.body)
  use types <- try(try_map(function.parameters, get_parameter_type))
  use result_type <- try(to_result(function.return, Nil))
  use body <- try(get_body_span(function.body))
  let parameter_names = map(function.parameters, get_parameter_text)
  let signature =
    [result_type, ..types]
    |> map(get_type_text(source, _))
    |> join(", ")
  let body_text =
    source
    |> get_span_text(body)
    |> get_body_tokens
    |> write_body(parameter_names, previous: Space)
  Ok(signature <> " = " <> body_text)
}

/// A `let`, a `use` or an `assert`; an expression on its own line is only
/// its expression.
fn is_binding(statement: Statement) -> Bool {
  case statement {
    Use(..) | Assignment(..) | Assert(..) -> True
    Expression(..) -> False
  }
}

fn get_statement_patterns(statement: Statement) -> List(Pattern) {
  case statement {
    Assignment(pattern:, ..) -> [pattern]
    Use(patterns:, ..) -> map(patterns, get_use_pattern)
    Assert(..) | Expression(..) -> []
  }
}

fn get_use_pattern(pattern: UsePattern) -> Pattern {
  pattern.pattern
}

fn get_case_patterns(expression: Expression) -> List(Pattern) {
  case expression {
    Case(clauses:, ..) -> flat_map(clauses, get_clause_patterns)
    _ -> []
  }
}

fn get_clause_patterns(clause: Clause) -> List(Pattern) {
  flatten(clause.patterns)
}

/// The pattern and each pattern inside it.
fn count_pattern_nodes(pattern: Pattern) -> Int {
  1 + sum(map(get_pattern_children(pattern), count_pattern_nodes))
}

fn get_pattern_children(pattern: Pattern) -> List(Pattern) {
  case pattern {
    PatternInt(..)
    | PatternFloat(..)
    | PatternString(..)
    | PatternDiscard(..)
    | PatternVariable(..)
    | PatternConcatenate(..) -> []
    PatternTuple(elements:, ..) -> elements
    PatternList(elements:, tail:, ..) -> append(elements, values([tail]))
    PatternAssignment(pattern:, ..) -> [pattern]
    PatternBitString(segments:, ..) -> map(segments, get_segment_pattern)
    PatternVariant(arguments:, ..) -> filter_map(arguments, get_field_pattern)
  }
}

fn get_segment_pattern(segment: #(Pattern, a)) -> Pattern {
  segment.0
}

/// The pattern of a field; a shorthand field is a variable of its own.
fn get_field_pattern(field: Field(Pattern)) -> Result(Pattern, Nil) {
  case field {
    ShorthandField(label:, location:) -> Ok(PatternVariable(location, label))
    LabelledField(item:, ..) | UnlabelledField(item) -> Ok(item)
  }
}

/// The shorthand fields of a call, a capture or a record update, such as
/// `total:`, each a variable that the parser keeps as no expression.
fn count_shorthand_fields(expression: Expression) -> Int {
  case expression {
    Call(arguments:, ..) -> count(arguments, is_shorthand)
    FnCapture(arguments_before:, arguments_after:, ..) ->
      count(append(arguments_before, arguments_after), is_shorthand)
    RecordUpdate(fields:, ..) -> count(fields, is_shorthand_update)
    _ -> 0
  }
}

fn is_shorthand(field: Field(Expression)) -> Bool {
  case field {
    ShorthandField(..) -> True
    LabelledField(..) | UnlabelledField(..) -> False
  }
}

fn is_shorthand_update(field: RecordUpdateField(Expression)) -> Bool {
  is_none(field.item)
}

fn guard_not_external(
  definition: Definition(Function),
  next: fn() -> Result(String, Nil),
) -> Result(String, Nil) {
  case is_external(definition) {
    True -> Error(Nil)
    False -> next()
  }
}

fn guard_written(
  body: List(Statement),
  next: fn() -> Result(String, Nil),
) -> Result(String, Nil) {
  case body {
    [Expression(Todo(..))] -> Error(Nil)
    _ -> next()
  }
}

fn get_parameter_type(parameter: FunctionParameter) -> Result(Type, Nil) {
  to_result(parameter.type_, Nil)
}

fn get_parameter_text(parameter: FunctionParameter) -> String {
  get_assignment_text(parameter.name)
}

fn get_type_text(source: String, type_: Type) -> String {
  source
  |> get_span_text(type_.location)
  |> get_body_tokens
  |> map(get_token_text)
  |> join(" ")
}

fn get_body_span(body: List(Statement)) -> Result(Span, Nil) {
  use first_statement <- try(first(body))
  use last_statement <- try(last(body))
  Ok(glance.Span(
    start: get_statement_span(first_statement).start,
    end: get_statement_span(last_statement).end,
  ))
}

fn get_statement_span(statement: Statement) -> Span {
  case statement {
    Use(location:, ..) | Assignment(location:, ..) | Assert(location:, ..) ->
      location
    Expression(expression) -> expression.location
  }
}

fn get_span_text(source: String, span: Span) -> String {
  get_utf8_slice(source, start: span.start, length: span.end - span.start)
}

fn get_body_tokens(text: String) -> List(Token) {
  text
  |> new
  |> discard_whitespace
  |> discard_comments
  |> lex
  |> map(get_token)
  |> filter(is_code_token)
}

fn get_token(pair: #(Token, Position)) -> Token {
  pair.0
}

fn is_code_token(token: Token) -> Bool {
  token != token.EndOfFile
}

fn write_body(
  tokens: List(Token),
  parameter_names: List(String),
  previous previous: Previous,
) -> String {
  case tokens {
    [] -> ""
    [Name(name), Colon, ..rest] ->
      name <> " : " <> write_body(rest, parameter_names, previous: Space)
    [Name(name), ..rest] ->
      write_name(name, parameter_names, previous)
      <> " "
      <> write_body(rest, parameter_names, previous: Space)
    [Dot, ..rest] ->
      ". " <> write_body(rest, parameter_names, previous: AfterDot)
    [token, ..rest] ->
      get_token_text(token)
      <> " "
      <> write_body(rest, parameter_names, previous: Space)
  }
}

fn write_name(
  name: String,
  parameter_names: List(String),
  previous previous: Previous,
) -> String {
  case previous, find_index(parameter_names, name) {
    Space, Ok(index) -> "$" <> to_string(index)
    _, _ -> name
  }
}

fn find_index(names: List(String), name: String) -> Result(Int, Nil) {
  names
  |> index_map(pair_with_index)
  |> key_find(name)
}

fn pair_with_index(name: String, index: Int) -> #(String, Int) {
  #(name, index)
}

fn get_token_text(token: Token) -> String {
  token.to_source(token)
}
