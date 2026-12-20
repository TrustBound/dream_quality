//// The places where a test uses hidden code: an item of `src` with
//// `@internal`, or an Erlang module that Gleam hides.
////
//// Each place is certain. An import names its module exactly, so `cart.x`
//// is the item `x` of the module that `cart` names, unless a name of the
//// test hides the alias: then a field `x` of a value `cart` is possible,
//// and a name that starts with a small letter gets no report. A name
//// with a capital letter after a dot is always a constructor, because a
//// field never starts with one.

import dream_quality.{
  type File, type Files, type Finding, type Texts, Source, create_finding,
  get_files, get_kind, get_module_name, get_paths, get_syntax,
}
import dream_quality/internal/hidden/items.{
  type InternalItem, ConstantItem, FunctionItem, TypeItem, get_internal_items,
}
import dream_quality/internal/hidden/visibility.{
  type HiddenModules, Hidden, get_visibility, parse_hidden_modules,
}
import dream_quality/internal/syntax/calls.{get_last_segment}
import dream_quality/internal/syntax/names.{
  type Name, get_assignment_text, walk_bound_names,
}
import dream_quality/internal/syntax/patterns.{walk_function_patterns}
import dream_quality/internal/syntax/tree.{walk_module_expressions}
import glance.{
  type Attribute, type Definition, type Expression, type Function, type Import,
  type Pattern, type Span, type UnqualifiedImport, FieldAccess, PatternVariant,
  RecordUpdate, String, Variable,
}
import gleam/list.{
  any, append, contains, filter, filter_map, find, flat_map, flatten, map,
}
import gleam/option.{None, Some}
import gleam/result.{try, values}
import gleam/string.{
  drop_end, drop_start, ends_with, lowercase, replace, slice, starts_with,
}

/// The items with `@internal` of one module of `src`.
type HiddenItems {
  HiddenItems(module: String, items: List(InternalItem))
}

/// What a test needs to know about the package.
type Package {
  Package(
    items: List(HiddenItems),
    modules: List(String),
    hidden: HiddenModules,
    erlang_files: List(String),
  )
}

/// An alias of an import, the module that it names, and whether a name of
/// the test hides it.
type Alias {
  Alias(text: String, module: String, is_shadowed: Bool)
}

/// Finds each place where a test, or another module outside `src`, uses
/// hidden code.
pub fn find_hidden_uses(files: Files, texts: Texts) -> List(Finding) {
  let all = get_files(files)
  let sources = filter(all, is_source)
  let package =
    Package(
      items: filter_map(sources, get_hidden_items),
      modules: map(sources, get_module_name),
      hidden: parse_hidden_modules(texts),
      erlang_files: filter(get_paths(texts), is_source_erlang_file),
    )
  all
  |> filter(is_outside_source)
  |> flat_map(find_file_uses(_, package))
}

fn is_source(file: File) -> Bool {
  get_kind(file) == Source
}

fn is_outside_source(file: File) -> Bool {
  get_kind(file) != Source
}

fn is_source_erlang_file(path: String) -> Bool {
  starts_with(path, "src/") && ends_with(path, ".erl")
}

fn get_hidden_items(file: File) -> Result(HiddenItems, Nil) {
  case get_internal_items(get_syntax(file)) {
    [] -> Error(Nil)
    items -> Ok(HiddenItems(module: get_module_name(file), items:))
  }
}

fn find_file_uses(file: File, package: Package) -> List(Finding) {
  let module = get_syntax(file)
  let bound = walk_bound_names(module)
  let aliases =
    module.imports
    |> filter_map(get_hidden_alias(_, package.items))
    |> map(create_alias(_, bound))
  flatten([
    flat_map(module.imports, find_import_uses(file, _, items: package.items)),
    flat_map(walk_module_expressions(module), find_expression_use(
      file,
      _,
      aliases:,
      items: package.items,
    )),
    flat_map(
      flat_map(module.functions, walk_function_patterns),
      find_pattern_use(file, _, aliases:, items: package.items),
    ),
    flat_map(module.functions, find_external_use(file, _, package:)),
  ])
}

/// The alias of an import of a module with hidden items, with the module.
fn get_hidden_alias(
  definition: Definition(Import),
  items: List(HiddenItems),
) -> Result(#(String, String), Nil) {
  let import_ = definition.definition
  case any(items, has_module(_, import_.module)) {
    True -> Ok(#(get_alias_text(import_), import_.module))
    False -> Error(Nil)
  }
}

fn get_alias_text(import_: Import) -> String {
  case import_.alias {
    Some(alias) -> get_assignment_text(alias)
    None -> get_last_segment(import_.module)
  }
}

fn create_alias(alias: #(String, String), bound: List(Name)) -> Alias {
  Alias(
    text: alias.0,
    module: alias.1,
    is_shadowed: any(bound, has_text(_, alias.0)),
  )
}

fn has_text(name: Name, text: String) -> Bool {
  name.text == text
}

fn has_module(items: HiddenItems, module: String) -> Bool {
  items.module == module
}

fn get_module_items(
  items: List(HiddenItems),
  module: String,
) -> List(InternalItem) {
  case find(items, has_module(_, module)) {
    Ok(found) -> found.items
    Error(Nil) -> []
  }
}

fn find_import_uses(
  file: File,
  definition: Definition(Import),
  items items: List(HiddenItems),
) -> List(Finding) {
  let import_ = definition.definition
  let module_items = get_module_items(items, import_.module)
  append(
    filter_map(import_.unqualified_values, find_value_import(
      file,
      _,
      import_:,
      items: module_items,
    )),
    filter_map(import_.unqualified_types, find_type_import(
      file,
      _,
      import_:,
      items: module_items,
    )),
  )
}

fn find_value_import(
  file: File,
  value: UnqualifiedImport,
  import_ import_: Import,
  items items: List(InternalItem),
) -> Result(Finding, Nil) {
  use item <- result.map(find_value_item(items, value.name))
  create_use_finding(
    file,
    import_.location,
    module: import_.module,
    name: value.name,
    item:,
  )
}

fn find_type_import(
  file: File,
  value: UnqualifiedImport,
  import_ import_: Import,
  items items: List(InternalItem),
) -> Result(Finding, Nil) {
  use item <- result.map(find(items, is_type_named(_, value.name)))
  create_use_finding(
    file,
    import_.location,
    module: import_.module,
    name: value.name,
    item:,
  )
}

/// The item with a value of this name: a function, a constant, or a
/// constructor of a type.
fn find_value_item(
  items: List(InternalItem),
  name: String,
) -> Result(InternalItem, Nil) {
  find(items, has_value(_, name))
}

fn has_value(item: InternalItem, name: String) -> Bool {
  case item.kind {
    FunctionItem | ConstantItem -> item.name == name
    TypeItem -> contains(item.constructors, name)
  }
}

fn is_type_named(item: InternalItem, name: String) -> Bool {
  item.kind == TypeItem && item.name == name
}

fn find_expression_use(
  file: File,
  expression: Expression,
  aliases aliases: List(Alias),
  items items: List(HiddenItems),
) -> List(Finding) {
  case expression {
    FieldAccess(location:, container: Variable(name: alias, ..), label:) ->
      find_qualified_use(file, location, alias:, name: label, aliases:, items:)
    RecordUpdate(location:, module: Some(alias), constructor:, ..) ->
      find_qualified_use(
        file,
        location,
        alias:,
        name: constructor,
        aliases:,
        items:,
      )
    _ -> []
  }
}

fn find_pattern_use(
  file: File,
  pattern: Pattern,
  aliases aliases: List(Alias),
  items items: List(HiddenItems),
) -> List(Finding) {
  case pattern {
    PatternVariant(location:, module: Some(alias), constructor:, ..) ->
      find_qualified_use(
        file,
        location,
        alias:,
        name: constructor,
        aliases:,
        items:,
      )
    _ -> []
  }
}

/// A use of `alias.name`. A name with a small letter counts only when no
/// name of the test hides the alias.
fn find_qualified_use(
  file: File,
  at: Span,
  alias alias: String,
  name name: String,
  aliases aliases: List(Alias),
  items items: List(HiddenItems),
) -> List(Finding) {
  case find(aliases, is_usable_alias(_, text: alias, name:)) {
    Ok(found) ->
      values([
        get_module_items(items, found.module)
        |> find_value_item(name)
        |> result.map(create_use_finding(
          file,
          at,
          module: found.module,
          name:,
          item: _,
        )),
      ])
    Error(Nil) -> []
  }
}

fn is_usable_alias(alias: Alias, text text: String, name name: String) -> Bool {
  alias.text == text && is_alias_seen(alias, name:)
}

/// Whether the alias is not shadowed, or the name is a type or a
/// constructor, which a variable cannot shadow.
fn is_alias_seen(alias: Alias, name name: String) -> Bool {
  !alias.is_shadowed || is_capital(name)
}

/// A name that starts with a capital letter, as a constructor does.
fn is_capital(name: String) -> Bool {
  let first = slice(name, 0, 1)
  lowercase(first) != first
}

fn create_use_finding(
  file: File,
  at: Span,
  module module: String,
  name name: String,
  item item: InternalItem,
) -> Finding {
  create_finding(
    file,
    at:,
    message: "this test uses "
      <> module
      <> "."
      <> name
      <> format_item_note(item, name)
      <> ": test it through the public API",
  )
}

fn format_item_note(item: InternalItem, name: String) -> String {
  case item.kind, item.name == name {
    TypeItem, False ->
      ", a constructor of " <> item.name <> ", which has @internal"
    _, _ -> ", which has @internal"
  }
}

fn find_external_use(
  file: File,
  definition: Definition(Function),
  package package: Package,
) -> List(Finding) {
  definition.attributes
  |> filter_map(get_erlang_module)
  |> filter_map(find_hidden_erlang(_, package))
  |> map(create_external_finding(file, definition.definition.location, found: _))
}

fn get_erlang_module(attribute: Attribute) -> Result(String, Nil) {
  case attribute.name, attribute.arguments {
    "external", [Variable(name: "erlang", ..), String(value: module, ..), _] ->
      Ok(module)
    _, _ -> Error(Nil)
  }
}

/// The Erlang module and what it is, when Gleam hides it: a module of
/// `src` that Gleam compiled, or an Erlang file of `src` in a place that
/// the patterns hide.
fn find_hidden_erlang(
  module: String,
  package: Package,
) -> Result(#(String, String), Nil) {
  let gleam_name = replace(module, "@", "/")
  case contains(package.modules, gleam_name) {
    True -> get_hidden_gleam_module(module, gleam_name, hidden: package.hidden)
    False -> get_hidden_erlang_file(module, package)
  }
}

fn get_hidden_gleam_module(
  module: String,
  gleam_name: String,
  hidden hidden: HiddenModules,
) -> Result(#(String, String), Nil) {
  case get_visibility(hidden, gleam_name) {
    Hidden -> Ok(#(module, "the hidden module " <> gleam_name))
    _ -> Error(Nil)
  }
}

fn get_hidden_erlang_file(
  module: String,
  package: Package,
) -> Result(#(String, String), Nil) {
  use path <- try(find(package.erlang_files, is_erlang_file_of(_, module)))
  let place = path |> drop_start(4) |> drop_end(4)
  case get_visibility(package.hidden, place) {
    Hidden -> Ok(#(module, "the file " <> path <> ", in a hidden place"))
    _ -> Error(Nil)
  }
}

fn is_erlang_file_of(path: String, module: String) -> Bool {
  get_last_segment(path) == module <> ".erl"
}

fn create_external_finding(
  file: File,
  at: Span,
  found found: #(String, String),
) -> Finding {
  create_finding(
    file,
    at:,
    message: "this test calls the Erlang module "
      <> found.0
      <> ", "
      <> found.1
      <> ": test it through the public API",
  )
}
