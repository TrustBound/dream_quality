//// What a rule needs to know about each item of `src` with `@internal`:
//// whether Gleam hides its module, whether it touches an opaque type of
//// its module, whether other code of its module uses it, and whether
//// another module of the package uses it.
////
//// Each answer can only lean to "yes, it is used", never to "no": the
//// names come from the text of each definition, so a name in a string or
//// a comment counts as a use. A rule that reports only on "no" is then
//// certain.

import dream_quality.{
  type File, type Files, type TextFile, type Texts, Source, Test, get_files,
  get_kind, get_module_name, get_source, get_syntax, get_text, get_text_files,
}
import dream_quality/internal/hidden/items.{
  type InternalItem, type Written, get_internal_items, get_text_names,
  get_written_definitions,
}
import dream_quality/internal/hidden/visibility.{
  type HiddenModules, type Visibility, get_visibility, parse_hidden_modules,
}
import dream_quality/internal/syntax/patterns.{walk_function_patterns}
import dream_quality/internal/syntax/tree.{
  walk_expression, walk_function_expressions,
}
import glance.{
  type Constant, type CustomType, type Definition, type Expression,
  type Function, type Module, type Pattern, type Span, type Variant,
  type VariantField, FieldAccess, LabelledVariantField, PatternVariant,
  RecordUpdate, UnlabelledVariantField, Variable,
}
import gleam/list.{any, append, filter, filter_map, flat_map, map, partition}
import gleam/option.{None}
import gleam/set.{type Set, from_list}

/// The facts about one item with `@internal`.
pub type ItemFacts {
  ItemFacts(
    file: File,
    module: String,
    item: InternalItem,
    visibility: Visibility,
    is_opaque_user: Bool,
    is_used_in_module: Bool,
    is_used_elsewhere: Bool,
  )
}

/// The names that the other code of the package writes: each module of
/// `src` and `dev`, and each Erlang or JavaScript file of `src`.
type OtherCode {
  OtherCode(module: String, names: Set(String))
}

/// Gets the facts about each item with `@internal` of each module of `src`.
pub fn get_item_facts(files: Files, texts: Texts) -> List(ItemFacts) {
  let hidden = parse_hidden_modules(texts)
  let all = get_files(files)
  let others =
    list.append(
      all |> filter(is_package_code) |> map(create_module_code),
      map(get_text_files(texts), create_text_code),
    )
  all
  |> filter(is_source)
  |> flat_map(get_file_facts(_, hidden:, others:))
}

fn is_source(file: File) -> Bool {
  get_kind(file) == Source
}

/// A module that is code of the package: not a test.
fn is_package_code(file: File) -> Bool {
  get_kind(file) != Test
}

fn create_module_code(file: File) -> OtherCode {
  OtherCode(
    module: get_module_name(file),
    names: from_list(get_text_names(get_source(file))),
  )
}

fn create_text_code(file: TextFile) -> OtherCode {
  OtherCode(module: "", names: from_list(get_text_names(get_text(file))))
}

fn get_file_facts(
  file: File,
  hidden hidden: HiddenModules,
  others others: List(OtherCode),
) -> List(ItemFacts) {
  let module = get_syntax(file)
  let name = get_module_name(file)
  let written = get_written_definitions(module, source: get_source(file))
  let opaque_users = get_opaque_users(module)
  let visibility = get_visibility(hidden, name)
  get_internal_items(module)
  |> map(create_item_facts(
    file,
    _,
    module: name,
    visibility:,
    written:,
    opaque_users:,
    others:,
  ))
}

fn create_item_facts(
  file: File,
  item: InternalItem,
  module module: String,
  visibility visibility: Visibility,
  written written: List(Written),
  opaque_users opaque_users: List(Span),
  others others: List(OtherCode),
) -> ItemFacts {
  let closure = get_closure(item, written)
  let #(inside, outside) = partition(written, is_in(_, closure))
  let defined = flat_map(inside, get_defines)
  ItemFacts(
    file:,
    module:,
    item:,
    visibility:,
    is_opaque_user: any(inside, is_at_any(_, opaque_users)),
    is_used_in_module: any(outside, has_written_name(_, defined)),
    is_used_elsewhere: any(others, is_item_used(_, item:, module:)),
  )
}

/// The definitions that move with the item: the item, and each private
/// definition that it names, again and again.
fn get_closure(item: InternalItem, written: List(Written)) -> List(Written) {
  find_closure_items(filter(written, is_at(_, item)), written)
}

fn is_at(written: Written, item: InternalItem) -> Bool {
  written.at == item.at
}

fn find_closure_items(
  closure: List(Written),
  written: List(Written),
) -> List(Written) {
  let names = flat_map(closure, get_names)
  let added =
    written
    |> filter(is_private)
    |> filter(is_not_in(_, closure))
    |> filter(has_defined_name(_, names))
  case added {
    [] -> closure
    _ -> find_closure_items(list.append(closure, added), written)
  }
}

fn is_private(written: Written) -> Bool {
  !written.is_public
}

fn is_in(written: Written, closure: List(Written)) -> Bool {
  any(closure, has_same_place(_, written))
}

fn is_not_in(written: Written, closure: List(Written)) -> Bool {
  !is_in(written, closure)
}

fn has_same_place(a: Written, b: Written) -> Bool {
  a.at == b.at
}

fn get_names(written: Written) -> List(String) {
  written.names
}

fn get_defines(written: Written) -> List(String) {
  written.defines
}

fn has_defined_name(written: Written, names: List(String)) -> Bool {
  any(written.defines, list.contains(names, _))
}

fn has_written_name(written: Written, names: List(String)) -> Bool {
  any(written.names, list.contains(names, _))
}

/// The constructors and the fields of each opaque type of the module.
fn get_opaque_names(module: Module) -> #(List(String), List(String)) {
  let opaque_types = filter_map(module.custom_types, get_opaque_type)
  #(
    flat_map(opaque_types, get_constructor_names),
    flat_map(opaque_types, get_field_names),
  )
}

fn get_opaque_type(
  definition: Definition(CustomType),
) -> Result(CustomType, Nil) {
  case definition.definition.opaque_ {
    True -> Ok(definition.definition)
    False -> Error(Nil)
  }
}

fn get_constructor_names(custom_type: CustomType) -> List(String) {
  map(custom_type.variants, get_variant_name)
}

fn get_variant_name(variant: Variant) -> String {
  variant.name
}

fn get_field_names(custom_type: CustomType) -> List(String) {
  custom_type.variants
  |> flat_map(get_variant_fields)
}

fn get_variant_fields(variant: Variant) -> List(String) {
  filter_map(variant.fields, get_field_label)
}

fn get_field_label(field: VariantField) -> Result(String, Nil) {
  case field {
    LabelledVariantField(label:, ..) -> Ok(label)
    UnlabelledVariantField(..) -> Error(Nil)
  }
}

fn is_at_any(written: Written, places: List(Span)) -> Bool {
  list.contains(places, written.at)
}

/// The places of the functions and constants of the module that build or
/// read an opaque type of the module: they use one of its constructors in
/// an expression, a record update or a pattern, or they read a field of
/// its name after a dot. A field of the same name of another type counts
/// too. A type written in a signature does not count.
fn get_opaque_users(module: Module) -> List(Span) {
  let #(constructors, fields) = get_opaque_names(module)
  append(
    module.functions
      |> filter(is_function_opaque_user(_, constructors:, fields:))
      |> map(get_function_place),
    module.constants
      |> filter(is_constant_opaque_user(_, constructors:, fields:))
      |> map(get_constant_place),
  )
}

fn is_function_opaque_user(
  definition: Definition(Function),
  constructors constructors: List(String),
  fields fields: List(String),
) -> Bool {
  any(walk_function_expressions(definition), is_opaque_expression(
    _,
    constructors:,
    fields:,
  ))
  || any(walk_function_patterns(definition), is_opaque_pattern(_, constructors))
}

fn is_constant_opaque_user(
  definition: Definition(Constant),
  constructors constructors: List(String),
  fields fields: List(String),
) -> Bool {
  any(walk_expression(definition.definition.value), is_opaque_expression(
    _,
    constructors:,
    fields:,
  ))
}

fn is_opaque_expression(
  expression: Expression,
  constructors constructors: List(String),
  fields fields: List(String),
) -> Bool {
  case expression {
    Variable(name:, ..) -> list.contains(constructors, name)
    RecordUpdate(constructor:, ..) -> list.contains(constructors, constructor)
    FieldAccess(label:, ..) -> list.contains(fields, label)
    _ -> False
  }
}

fn is_opaque_pattern(pattern: Pattern, constructors: List(String)) -> Bool {
  case pattern {
    PatternVariant(module: None, constructor:, ..) ->
      list.contains(constructors, constructor)
    _ -> False
  }
}

fn get_function_place(definition: Definition(Function)) -> Span {
  definition.definition.location
}

fn get_constant_place(definition: Definition(Constant)) -> Span {
  definition.definition.location
}

/// Whether other code of the package names the item, or a constructor of
/// it. The module of the item does not count.
fn is_item_used(
  code: OtherCode,
  item item: InternalItem,
  module module: String,
) -> Bool {
  code.module != module
  && any([item.name, ..item.constructors], set.contains(code.names, _))
}
