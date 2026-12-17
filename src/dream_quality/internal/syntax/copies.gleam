//// The key of a function for the search of copies: the types of its
//// parameters, its result type and its body, with each parameter in the
//// body written as its place. Two functions with the same key have the same
//// parameter types, the same result type and the same body, and only the
//// names of their parameters can differ.

import dream_quality/internal/syntax/byte.{get_utf8_slice}
import dream_quality/internal/syntax/calls.{is_external}
import dream_quality/internal/syntax/names.{get_assignment_text}
import dream_quality/internal/syntax/tree.{walk_body_expressions}
import glance.{
  type Definition, type Function, type FunctionParameter, type Span,
  type Statement, type Type, Assert, Assignment, Expression, Todo, Use,
}
import gleam/int.{to_string}
import gleam/list.{
  filter, first, index_map, key_find, last, length, map, try_map,
}
import gleam/option.{to_result}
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
