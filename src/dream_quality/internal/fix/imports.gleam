//// The fix of a needless module name: write the name without its module,
//// and add it to the import of the module. All fixes of one import add the
//// same names, so the command makes them together. When the fixes remove
//// each use of a module name that the import gives with `as`, they also
//// remove the `as` part, because Gleam warns about a name that is not used.
//// When another import ends with the same name, they write `as _` in its
//// place, because two imports with one name do not compile.

import dream_quality.{type Edit, type Fix, Edit, Fix, Safe}
import dream_quality/internal/syntax/byte.{get_utf8_byte_count, get_utf8_slice}
import dream_quality/internal/syntax/calls.{get_last_segment}
import glance.{
  type Definition, type Import, type Span, type UnqualifiedImport, Named, Span,
}
import gleam/list.{any, count, filter, find, flatten, length, map, unique}
import gleam/option.{Some}
import gleam/result.{try}
import gleam/string.{contains, ends_with, join, split_once, starts_with}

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

/// What each fix of a file needs.
type FixContext {
  FixContext(
    path: String,
    source: String,
    imports: List(Definition(Import)),
    fixable: List(QualifiedUse),
    written: List(String),
  )
}

/// The fix of each use, in the order of the uses. `written` holds the
/// module name of each name that the source writes with its module, also
/// the uses that clash. A use has no fix when the import already holds the
/// name under another name, or when the text of the import is not the
/// plain form that the fix can change, such as an import with a comment.
pub fn create_import_fixes(
  path path: String,
  source source: String,
  imports imports: List(Definition(Import)),
  uses uses: List(QualifiedUse),
  written written: List(String),
) -> List(Result(Fix, Nil)) {
  let fixable = filter(uses, is_new_in_import(_, imports))
  let context = FixContext(path:, source:, imports:, fixable:, written:)
  map(uses, create_import_fix(_, context))
}

fn create_import_fix(
  use_: QualifiedUse,
  context: FixContext,
) -> Result(Fix, Nil) {
  use <- require_fixable(use_, context.fixable)
  use definition <- try(find_import(context.imports, use_.alias))
  let same_module = filter(context.fixable, has_alias(_, use_.alias))
  let items =
    same_module
    |> map(get_item)
    |> unique
  use insert <- try(create_insert(context.source, definition.definition, items))
  use alias_edits <- try(get_alias_edits(
    definition.definition,
    context:,
    fixed: same_module,
  ))
  let name_edits = case alias_edits {
    [] -> [create_name_edit(use_, context.path)]
    _ -> map(same_module, create_name_edit(_, context.path))
  }
  Ok(Fix(
    title: "Import " <> use_.name,
    safety: Safe,
    edits: flatten([
      name_edits,
      [Edit(path: context.path, span: insert.0, text: insert.1)],
      alias_edits,
    ]),
  ))
}

/// The edits that change ` as name` of the import, when the fixes leave no
/// use of the name. An empty list when uses stay, or when the import has no
/// `as` part. An error when the text of the import does not end with
/// ` as name`.
fn get_alias_edits(
  import_: Import,
  context context: FixContext,
  fixed fixed: List(QualifiedUse),
) -> Result(List(Edit), Nil) {
  case import_.alias {
    Some(Named(name)) -> get_named_alias_edits(import_, name:, context:, fixed:)
    _ -> Ok([])
  }
}

/// Removes ` as name`, or puts ` as _` in its place when another import
/// ends with the last name of the module. The other import counts with its
/// last name too, because a fix of the same file can remove its `as` part.
fn get_named_alias_edits(
  import_: Import,
  name name: String,
  context context: FixContext,
  fixed fixed: List(QualifiedUse),
) -> Result(List(Edit), Nil) {
  let start = import_.location.start
  let text =
    get_utf8_slice(context.source, start:, length: import_.location.end - start)
  let tail = " as " <> name
  let module_name = get_last_segment(import_.module)
  let leaves_uses = count(context.written, is_equal(_, name)) > length(fixed)
  let clashes =
    context.imports
    |> filter(is_other_import(_, import_))
    |> any(is_possible_name(_, module_name))
  let at = import_.location.end - get_utf8_byte_count(tail)
  let span = Span(at, import_.location.end)
  find_alias_edits(
    Edit(path: context.path, span:, text: ""),
    leaves_uses:,
    has_tail: ends_with(text, tail),
    clashes:,
  )
}

/// No edit when uses stay, an error when the text of the import is not in
/// its plain form, else the removal, or ` as _` when the name clashes.
fn find_alias_edits(
  removal: Edit,
  leaves_uses leaves_uses: Bool,
  has_tail has_tail: Bool,
  clashes clashes: Bool,
) -> Result(List(Edit), Nil) {
  case leaves_uses, has_tail, clashes {
    True, _, _ -> Ok([])
    False, False, _ -> Error(Nil)
    False, True, False -> Ok([removal])
    False, True, True -> Ok([Edit(..removal, text: " as _")])
  }
}

/// When the fix also removes the `as` part, one fix alone must write each
/// fixed name of the module without the module, or the code would not
/// compile.
fn create_name_edit(use_: QualifiedUse, path: String) -> Edit {
  Edit(path:, span: use_.at, text: use_.name)
}

fn is_equal(text: String, other: String) -> Bool {
  text == other
}

fn is_possible_name(definition: Definition(Import), name: String) -> Bool {
  is_import_of(definition, name)
  || get_last_segment(definition.definition.module) == name
}

fn is_other_import(definition: Definition(Import), import_: Import) -> Bool {
  definition.definition != import_
}

fn require_fixable(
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
