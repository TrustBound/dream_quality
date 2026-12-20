//// The doc comments of a module, from its tokens: which definition and
//// which constructor has one, and what it says. The syntax tree has no
//// comments, so this module reads the tokens between two definitions.

import glance.{
  type Constant, type CustomType, type Definition, type Function, type Import,
  type Module, type Span, type TypeAlias,
}
import gleam/int.{compare}
import gleam/list.{
  any, drop, drop_while, filter, filter_map, flatten, last, map, sort,
}
import gleam/order.{type Order}
import gleam/string.{join}
import glexer.{type Position, discard_whitespace, lex, new}
import glexer/token.{
  type Token, CommentDoc, CommentModule, LeftBrace, LeftParen, RightBrace,
  RightParen, UpperName,
}

/// The tokens of a source, each with its byte offset.
pub opaque type Tokens {
  Tokens(items: List(#(Token, Int)))
}

/// The tokens of the source, also the comments.
pub fn create_tokens(source: String) -> Tokens {
  source
  |> new
  |> discard_whitespace
  |> lex
  |> map(get_token_offset)
  |> Tokens
}

/// Whether the module has a `////` comment.
pub fn has_module_comment(tokens: Tokens) -> Bool {
  any(tokens.items, is_module_comment)
}

/// The spans of every top-level definition of the module, in source order.
pub fn get_definition_spans(module: Module) -> List(Span) {
  flatten([
    map(module.imports, get_import_span),
    map(module.custom_types, get_custom_type_span),
    map(module.type_aliases, get_type_alias_span),
    map(module.constants, get_constant_span),
    map(module.functions, get_function_span),
  ])
  |> sort(compare_spans)
}

/// The text of the doc comment of the definition at `span`: the `///`
/// lines between the end of the definition before it and its start. It is
/// an error when there is none.
pub fn get_doc_comment(
  tokens: Tokens,
  spans spans: List(Span),
  span span: Span,
) -> Result(String, Nil) {
  let start = get_previous_end(spans, span)
  case filter_map(tokens.items, get_doc_between(_, start, span.start)) {
    [] -> Error(Nil)
    lines -> Ok(join(lines, "\n"))
  }
}

/// The constructors of the custom type at `span`, each with whether a doc
/// comment is directly before it. A doc comment of a field is inside the
/// constructor, so it does not count.
pub fn get_constructor_docs(
  tokens: Tokens,
  span: Span,
) -> List(#(String, Bool)) {
  tokens.items
  |> filter(is_inside(_, span))
  |> drop_while(is_not_left_brace)
  |> drop(1)
  |> walk_constructors(depth: 0, has_doc: False)
}

fn get_token_offset(pair: #(Token, Position)) -> #(Token, Int) {
  #(pair.0, { pair.1 }.byte_offset)
}

fn is_module_comment(pair: #(Token, Int)) -> Bool {
  case pair.0 {
    CommentModule(_) -> True
    _ -> False
  }
}

fn get_import_span(definition: Definition(Import)) -> Span {
  definition.definition.location
}

fn get_custom_type_span(definition: Definition(CustomType)) -> Span {
  definition.definition.location
}

fn get_type_alias_span(definition: Definition(TypeAlias)) -> Span {
  definition.definition.location
}

fn get_constant_span(definition: Definition(Constant)) -> Span {
  definition.definition.location
}

fn get_function_span(definition: Definition(Function)) -> Span {
  definition.definition.location
}

fn compare_spans(a: Span, b: Span) -> Order {
  compare(a.start, b.start)
}

fn get_previous_end(spans: List(Span), span: Span) -> Int {
  spans
  |> filter(is_before(_, span))
  |> last
  |> get_end
}

fn is_before(other: Span, span: Span) -> Bool {
  other.end <= span.start
}

fn get_end(span: Result(Span, Nil)) -> Int {
  case span {
    Ok(found) -> found.end
    Error(Nil) -> 0
  }
}

fn get_doc_between(
  pair: #(Token, Int),
  start: Int,
  end end: Int,
) -> Result(String, Nil) {
  case pair {
    #(CommentDoc(text), offset) if offset >= start && offset < end -> Ok(text)
    _ -> Error(Nil)
  }
}

fn is_inside(pair: #(Token, Int), span: Span) -> Bool {
  pair.1 >= span.start && pair.1 < span.end
}

fn is_not_left_brace(pair: #(Token, Int)) -> Bool {
  pair.0 != LeftBrace
}

fn walk_constructors(
  items: List(#(Token, Int)),
  depth depth: Int,
  has_doc has_doc: Bool,
) -> List(#(String, Bool)) {
  case items {
    [] -> []
    [#(LeftParen, _), ..rest] ->
      walk_constructors(rest, depth: depth + 1, has_doc: False)
    [#(RightParen, _), ..rest] ->
      walk_constructors(rest, depth: depth - 1, has_doc: False)
    [#(RightBrace, _), ..] if depth == 0 -> []
    [#(CommentDoc(_), _), ..rest] if depth == 0 ->
      walk_constructors(rest, depth:, has_doc: True)
    [#(UpperName(name), _), ..rest] if depth == 0 -> [
      #(name, has_doc),
      ..walk_constructors(rest, depth:, has_doc: False)
    ]
    [_, ..rest] -> walk_constructors(rest, depth:, has_doc:)
  }
}
