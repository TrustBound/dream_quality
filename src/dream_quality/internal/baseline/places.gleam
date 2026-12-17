//// The place of a problem in its file, as the baseline names it. In a
//// Gleam module it is the definition that holds the problem, such as
//// `fn load_cart`, or `module` outside each definition. In any other file
//// it is `file`.

import dream_quality/internal/syntax/byte.{get_utf8_slice}
import glance.{
  type Constant, type CustomType, type Definition, type Function, type Import,
  type Module, type Span, type TypeAlias, module,
}
import gleam/list.{any, find, flatten, map, reverse}
import gleam/pair.{first, second}
import gleam/result.{map as map_result, unwrap}
import gleam/string.{ends_with, split_once}
import glexer.{discard_comments, discard_whitespace, lex, new}
import glexer/token.{type Token, Colon, Dot, EndOfFile, Name, UpperName}

/// One definition of a module: its name in the baseline, such as
/// `fn load_cart`, and its bytes.
pub type Item {
  Item(name: String, start: Int, end: Int)
}

/// The place of a problem in a Gleam module outside each definition.
pub const module_place = "module"

/// The place of a problem in a file that is not a Gleam module.
pub const file_place = "file"

/// The definitions of a Gleam module. A file that is not a Gleam module,
/// or that does not parse, has none.
pub fn get_items(path: String, source: String) -> List(Item) {
  case ends_with(path, ".gleam"), module(source) {
    True, Ok(parsed) -> get_module_items(parsed)
    _, _ -> []
  }
}

/// The place of the byte `start` of the file at `path`.
pub fn get_place(
  path: String,
  items items: List(Item),
  start start: Int,
) -> String {
  case ends_with(path, ".gleam") {
    True -> get_item_place(items, start)
    False -> file_place
  }
}

/// The definition with the name of the place.
pub fn find_item(items: List(Item), place: String) -> Result(Item, Nil) {
  find(items, has_name(_, place))
}

/// The code of a definition: its tokens, with no white space and no
/// comments, so that two definitions that differ only in their layout give
/// the same code. The text of a string is part of its token. Each use of
/// its own name is one marker, so that two definitions that differ only in
/// their names give the same code. A use of the name is a name token equal
/// to it, with no `.` before it, and no `:` after it as a label.
pub fn get_item_code(source: String, item: Item) -> List(Token) {
  get_utf8_slice(source, start: item.start, length: item.end - item.start)
  |> new
  |> discard_whitespace
  |> discard_comments
  |> lex
  |> map(first)
  |> mark_own_name(
    name: get_bare_name(item.name),
    previous: EndOfFile,
    marked: [],
  )
}

/// Whether the file has a definition with the name of the place.
pub fn is_item_of(items: List(Item), place: String) -> Bool {
  any(items, has_name(_, place))
}

/// The name of a place without its kind: `load_cart` for `fn load_cart`.
fn get_bare_name(place: String) -> String {
  split_once(place, " ")
  |> map_result(second)
  |> unwrap(place)
}

fn mark_own_name(
  tokens: List(Token),
  name name: String,
  previous previous: Token,
  marked marked: List(Token),
) -> List(Token) {
  case tokens {
    [] -> reverse(marked)
    [token, ..rest] ->
      mark_own_name(rest, name:, previous: token, marked: [
        mark_token(token, name:, previous:, next: list.first(rest)),
        ..marked
      ])
  }
}

/// The marker of the own name is an empty name, which no source has.
fn mark_token(
  token: Token,
  name name: String,
  previous previous: Token,
  next next: Result(Token, Nil),
) -> Token {
  case is_marked(token, name:, previous:, next:) {
    True -> Name("")
    False -> token
  }
}

/// A use of the own name: not after a `.`, and not a label before `:`.
fn is_marked(
  token: Token,
  name name: String,
  previous previous: Token,
  next next: Result(Token, Nil),
) -> Bool {
  is_own_name_use(token, name:, previous:) && next != Ok(Colon)
}

fn is_own_name_use(
  token: Token,
  name name: String,
  previous previous: Token,
) -> Bool {
  is_own_name(token, name) && previous != Dot
}

fn is_own_name(token: Token, name: String) -> Bool {
  case token {
    Name(text) -> text == name
    UpperName(text) -> text == name
    _ -> False
  }
}

fn get_item_place(items: List(Item), start: Int) -> String {
  find(items, holds_byte(_, start))
  |> map_result(get_item_name)
  |> unwrap(module_place)
}

fn get_module_items(parsed: Module) -> List(Item) {
  flatten([
    map(parsed.functions, create_function_item),
    map(parsed.custom_types, create_type_item),
    map(parsed.type_aliases, create_alias_item),
    map(parsed.constants, create_constant_item),
    map(parsed.imports, create_import_item),
  ])
}

fn create_function_item(definition: Definition(Function)) -> Item {
  let function = definition.definition
  create_item("fn " <> function.name, function.location)
}

fn create_type_item(definition: Definition(CustomType)) -> Item {
  let custom = definition.definition
  create_item("type " <> custom.name, custom.location)
}

fn create_alias_item(definition: Definition(TypeAlias)) -> Item {
  let alias = definition.definition
  create_item("type " <> alias.name, alias.location)
}

fn create_constant_item(definition: Definition(Constant)) -> Item {
  let constant = definition.definition
  create_item("const " <> constant.name, constant.location)
}

fn create_import_item(definition: Definition(Import)) -> Item {
  let import_ = definition.definition
  create_item("import " <> import_.module, import_.location)
}

fn create_item(name: String, location: Span) -> Item {
  Item(name:, start: location.start, end: location.end)
}

fn holds_byte(item: Item, start: Int) -> Bool {
  item.start <= start && start < item.end
}

fn has_name(item: Item, place: String) -> Bool {
  item.name == place
}

fn get_item_name(item: Item) -> String {
  item.name
}
