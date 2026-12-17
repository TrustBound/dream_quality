//// The fix of a needless module name: write the name without its module,
//// and add it to the import of the module. All fixes of one import add the
//// same names, so the command makes them together.

import dream_quality.{type Fix, Edit, Fix, Safe}
import dream_quality/internal/byte.{get_utf8_byte_count, get_utf8_slice}
import dream_quality/internal/syntax/calls.{get_last_segment}
import glance.{
  type Definition, type Import, type Span, type UnqualifiedImport, Named, Span,
}
import gleam/list.{any, filter, find, map, unique}
import gleam/option.{Some}
import gleam/result.{try}
import gleam/string.{contains, join, split_once, starts_with}

/// A name that the source writes with its module, as `list.map`.
pub type QualifiedUse {
  QualifiedUse(
    /// The name of the module in the source, as `list`.
    alias: String,
    /// The name after the dot, as `map`.
    name: String,
    /// The bytes of `list.map`.
    at: Span,
    /// Whether the name is in the place of a type.
    is_type: Bool,
  )
}

/// The fix of each use, in the order of the uses. A use has no fix when
/// the import already holds the name under another name, or when the text
/// of the import is not the plain form that the fix can change, such as an
/// import with a comment.
pub fn create_import_fixes(
  path path: String,
  source source: String,
  imports imports: List(Definition(Import)),
  uses uses: List(QualifiedUse),
) -> List(Result(Fix, Nil)) {
  let fixable = filter(uses, is_new_in_import(_, imports))
  map(uses, create_import_fix(_, path:, source:, imports:, fixable:))
}

fn create_import_fix(
  use_: QualifiedUse,
  path path: String,
  source source: String,
  imports imports: List(Definition(Import)),
  fixable fixable: List(QualifiedUse),
) -> Result(Fix, Nil) {
  use <- guard_fixable(use_, fixable)
  use definition <- try(find_import(imports, use_.alias))
  let items =
    fixable
    |> filter(has_alias(_, use_.alias))
    |> map(get_item)
    |> unique
  use insert <- try(create_insert(source, definition.definition, items))
  Ok(
    Fix(title: "Import " <> use_.name, safety: Safe, edits: [
      Edit(path:, span: use_.at, text: use_.name),
      Edit(path:, span: insert.0, text: insert.1),
    ]),
  )
}

fn guard_fixable(
  use_: QualifiedUse,
  fixable fixable: List(QualifiedUse),
  next next: fn() -> Result(Fix, Nil),
) -> Result(Fix, Nil) {
  case list.contains(fixable, use_) {
    True -> next()
    False -> Error(Nil)
  }
}

fn has_alias(use_: QualifiedUse, alias: String) -> Bool {
  use_.alias == alias
}

/// The text that the import gets for the use: `type Name` for a type.
fn get_item(use_: QualifiedUse) -> String {
  case use_.is_type {
    True -> "type " <> use_.name
    False -> use_.name
  }
}

/// Whether the import of the module holds no item with the name, as
/// `{map as list_map}` does for `map`.
fn is_new_in_import(
  use_: QualifiedUse,
  imports: List(Definition(Import)),
) -> Bool {
  find_import(imports, use_.alias)
  |> result.map(has_item(_, use_))
  == Ok(False)
}

fn has_item(definition: Definition(Import), use_: QualifiedUse) -> Bool {
  let import_ = definition.definition
  let items = case use_.is_type {
    True -> import_.unqualified_types
    False -> import_.unqualified_values
  }
  any(items, has_item_name(_, use_.name))
}

fn has_item_name(item: UnqualifiedImport, name: String) -> Bool {
  item.name == name
}

fn find_import(
  imports: List(Definition(Import)),
  alias: String,
) -> Result(Definition(Import), Nil) {
  find(imports, is_import_of(_, alias))
}

fn is_import_of(definition: Definition(Import), alias: String) -> Bool {
  get_import_alias(definition.definition) == alias
}

fn get_import_alias(import_: Import) -> String {
  case import_.alias {
    Some(Named(name)) -> name
    _ -> get_last_segment(import_.module)
  }
}

/// Where the names go and the text to insert: after `{`, or a new `.{...}`
/// after the module path. The text of the import must start with
/// `import <module>` and hold no comment.
fn create_insert(
  source: String,
  import_ import_: Import,
  items items: List(String),
) -> Result(#(Span, String), Nil) {
  let start = import_.location.start
  let text =
    get_utf8_slice(source, start:, length: import_.location.end - start)
  let head = "import " <> import_.module
  case starts_with(text, head), contains(text, "//") {
    True, False -> Ok(get_insert(text, head, start:, items:))
    _, _ -> Error(Nil)
  }
}

fn get_insert(
  text: String,
  head: String,
  start start: Int,
  items items: List(String),
) -> #(Span, String) {
  case split_once(text, "{") {
    Ok(#(before, _)) -> {
      let at = start + get_utf8_byte_count(before) + 1
      #(Span(at, at), join(items, ", ") <> ", ")
    }
    Error(Nil) -> {
      let at = start + get_utf8_byte_count(head)
      #(Span(at, at), ".{" <> join(items, ", ") <> "}")
    }
  }
}
