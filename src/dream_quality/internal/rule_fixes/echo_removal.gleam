//// The unsafe fix of `Lint.NoEcho`: the expression stays, and `echo` goes.
//// `echo x` gives `x`, `x |> echo` gives `x`, and `as "label"` goes with
//// its `echo`. The program no longer prints, so the compiled code
//// changes, and the fix is unsafe.
////
//// Gleam warns about a value that a statement computes and does not use.
//// So in a statement that is not the last of its block, the fix keeps the
//// value only when it is a call or a pipe, which can do work. A variable
//// or a literal there does nothing, so the fix removes the statement.
//// Any other value there gets no fix.

import dream_quality.{type Edit, type Fix, Edit, Fix, Unsafe}
import dream_quality/internal/syntax/tree.{
  get_function_body, get_inner_statements, walk_module_expressions,
}
import glance.{
  type Expression, type Module, type Span, type Statement, BinaryOperator, Call,
  Echo, Expression, Float, Int, Pipe, Span, String, Variable,
}
import gleam/bool.{guard}
import gleam/list.{any, append, drop, filter_map, find, flat_map, map, reverse}
import gleam/option.{type Option, None, Some}
import gleam/result.{try}
import glexer.{type Position, Position, lex, new}
import glexer/token.{type Token, CommentDoc, CommentModule, CommentNormal}

/// What the fix of each `echo` needs from the rest of the module.
pub opaque type EchoContext {
  EchoContext(pipes: List(PipedEcho), unused: List(Span), comments: List(Int))
}

/// One `echo`: its place, the value after it, which a piped `echo` does
/// not have, and its label.
pub type EchoParts {
  EchoParts(
    location: Span,
    value: Option(Expression),
    label: Option(Expression),
  )
}

/// An `echo` at the end of a pipe: the value before it, and the place of
/// the whole pipe.
type PipedEcho {
  PipedEcho(echo_span: Span, left: Expression, pipe: Span)
}

/// The value that the fix keeps, the place that it starts the statement
/// from, and the bytes that go.
type Kept {
  Kept(value: Expression, root: Span, removed: List(Span))
}

/// Reads the pipes, the statements whose value is not used, and the byte
/// where each comment starts, once for each module.
pub fn get_echo_context(module: Module, source source: String) -> EchoContext {
  let expressions = walk_module_expressions(module)
  EchoContext(
    pipes: filter_map(expressions, get_piped_echo),
    unused: get_bodies(module, expressions)
      |> flat_map(get_unused_spans),
    comments: filter_map(lex(new(source)), get_comment_start),
  )
}

/// The parts of an `echo`, for the walk of the expressions of a module.
pub fn get_echo_parts(expression: Expression) -> Result(EchoParts, Nil) {
  case expression {
    Echo(location:, expression: value, message: label) ->
      Ok(EchoParts(location:, value:, label:))
    _ -> Error(Nil)
  }
}

/// The fix of one `echo`, at the path of its module.
pub fn get_echo_fix(
  parts: EchoParts,
  path path: String,
  context context: EchoContext,
) -> Result(Fix, Nil) {
  use kept <- try(get_kept(parts, context))
  use removed <- try(find_removed_spans(kept, context))
  use <- guard(any(removed, has_comment(_, context.comments)), Error(Nil))
  Ok(Fix(
    title: "Remove echo",
    safety: Unsafe(because: "the compiled code changes"),
    edits: map(removed, create_edit(_, path)),
  ))
}

/// The lexer reads every text, so each comment has its place, and a `//`
/// in a string is not one.
fn get_comment_start(token: #(Token, Position)) -> Result(Int, Nil) {
  case token {
    #(CommentNormal(_), Position(start))
    | #(CommentDoc(_), Position(start))
    | #(CommentModule(_), Position(start)) -> Ok(start)
    _ -> Error(Nil)
  }
}

/// A comment that starts in the bytes that go would go with them, so the
/// fix is left out.
fn has_comment(span: Span, comments: List(Int)) -> Bool {
  any(comments, is_in_span(_, span))
}

fn is_in_span(start: Int, span: Span) -> Bool {
  start >= span.start && start < span.end
}

fn create_edit(span: Span, path: String) -> Edit {
  Edit(path:, span:, text: "")
}

fn get_kept(parts: EchoParts, context: EchoContext) -> Result(Kept, Nil) {
  case parts.value {
    Some(value) ->
      Ok(
        Kept(value:, root: parts.location, removed: [
          Span(parts.location.start, value.location.start),
          ..get_message_span(value.location.end, parts.label)
        ]),
      )
    None ->
      find(context.pipes, is_pipe_of(_, parts.location))
      |> result.map(create_kept)
  }
}

fn get_message_span(end: Int, message: Option(Expression)) -> List(Span) {
  case message {
    Some(message) -> [Span(end, message.location.end)]
    None -> []
  }
}

fn is_pipe_of(piped: PipedEcho, location: Span) -> Bool {
  piped.echo_span == location
}

/// `x |> echo` keeps `x`: the bytes from its end to the end of `echo`
/// go, with `|>`.
fn create_kept(piped: PipedEcho) -> Kept {
  Kept(value: piped.left, root: piped.pipe, removed: [
    Span(piped.left.location.end, piped.echo_span.end),
  ])
}

/// In a statement whose value is not used, a call stays, a variable or a
/// literal goes with its statement, and any other value has no fix.
fn find_removed_spans(
  kept: Kept,
  context: EchoContext,
) -> Result(List(Span), Nil) {
  case any(context.unused, is_same_span(_, kept.root)), kept.value {
    False, _ -> Ok(kept.removed)
    True, Call(..) | True, BinaryOperator(name: Pipe, ..) -> Ok(kept.removed)
    True, Variable(..) | True, Int(..) | True, Float(..) | True, String(..) ->
      Ok([kept.root])
    True, _ -> Error(Nil)
  }
}

fn is_same_span(span: Span, other: Span) -> Bool {
  span == other
}

fn get_piped_echo(expression: Expression) -> Result(PipedEcho, Nil) {
  case expression {
    BinaryOperator(
      location:,
      name: Pipe,
      left:,
      right: Echo(location: echo_span, expression: None, ..),
    ) -> Ok(PipedEcho(echo_span:, left:, pipe: location))
    _ -> Error(Nil)
  }
}

/// The body of each function, block and anonymous function.
fn get_bodies(
  module: Module,
  expressions: List(Expression),
) -> List(List(Statement)) {
  map(module.functions, get_function_body)
  |> append(map(expressions, get_inner_statements))
}

/// The places of the expression statements before the last statement of
/// a body: their value is not used.
fn get_unused_spans(body: List(Statement)) -> List(Span) {
  body
  |> reverse
  |> drop(1)
  |> filter_map(get_expression_span)
}

fn get_expression_span(statement: Statement) -> Result(Span, Nil) {
  case statement {
    Expression(expression) -> Ok(expression.location)
    _ -> Error(Nil)
  }
}
