//// Optional rules about modules and their imports: the order of the parts
//// of a file, a name that is both a module and a folder, the folders under
//// `internal/`, needless module names, and forbidden imports.
//// No rule is on until a team adds it to its standards.

import dream_quality.{
  type File, type Files, type Finding, type Fix, type Rule, type Settings,
  type Texts, type TextsSetting, AllFiles, OnModules, OnTexts, Source, add_fix,
  create_file_finding, create_finding, create_line_finding, create_rule,
  create_texts_setting, get_files, get_kind, get_module_name, get_path,
  get_paths as get_package_paths, get_source, get_syntax, get_texts,
  set_allowed_inputs, set_input, set_ordered, set_texts,
}
import dream_quality/internal/files/glob.{is_match}
import dream_quality/internal/fix/file_order.{
  type Placed, Placed, create_order_fix,
}
import dream_quality/internal/fix/imports.{
  type QualifiedUse, QualifiedUse, create_import_fixes,
}
import dream_quality/internal/syntax/byte.{get_line_number}
import dream_quality/internal/syntax/calls.{
  get_last_segment, has_internal_attribute,
}
import dream_quality/internal/syntax/names.{
  type Name, get_assignment_text, walk_bound_names, walk_defined_names,
}
import dream_quality/internal/syntax/types.{walk_module_types}
import glance.{
  type Constant, type CustomType, type Definition, type Function, type Import,
  type Module, type Publicity, type Span, type Type, type TypeAlias,
  type UnqualifiedImport, NamedType, Public, Span,
}
import gleam/dict.{type Dict, get, upsert}
import gleam/int.{compare, to_string}
import gleam/list.{
  any, append, contains, filter, filter_map, flat_map, flatten, fold, index_map,
  key_find, map, reverse, sort, zip,
}
import gleam/option.{type Option, None, Some}
import gleam/order
import gleam/result.{is_ok}
import gleam/set.{type Set, from_list, insert}
import gleam/string.{
  contains as contains_text, drop_end, ends_with, length, split, starts_with,
}
import glexer.{type Position, discard_comments, discard_whitespace, lex}
import glexer/token.{type Token, Dot, UpperName}

/// A part of a file, for `order_in_file`.
pub type FilePart {
  /// The `import` lines.
  Imports
  /// The custom types and the type aliases.
  Types
  /// The constants.
  Constants
  /// The functions with `pub`.
  PublicFunctions
  /// The functions without `pub`.
  PrivateFunctions
}

/// One definition of a file: where it starts, its part and the rank of the
/// part in the order.
type Item {
  Item(span: Span, part: FilePart, rank: Int)
}

/// A name written with the name of a module, as `list.map`.
type QualifiedName {
  QualifiedName(alias: String, name: String, at: Span)
}

/// Makes the rule `Modules.Order`: the parts of a file come in the order
/// `order`.
///
/// Returns the rule with the setting `order`. A part that is not in the
/// list can be anywhere, and so can a function with `@internal`, which is
/// public but not in the docs. The rule reports each definition that comes
/// after a definition of a part that the list puts later. Its safe fix
/// moves each definition, with the comments and the attributes right above
/// it, to the place of its part. There is no fix when other text, such as a
/// section line, is between two definitions, or when two definitions share
/// a line.
///
/// ### Add the rule <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/rules/order_in_file.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/modules.{
///   Imports, PrivateFunctions, PublicFunctions, Types, order_in_file,
/// }
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The standards of a team with the rule `Modules.Order`.
/// pub fn create_shop_standards() -> Standards {
///   create_standards()
///   |> add_rule(
///     order_in_file(order: [Imports, Types, PublicFunctions, PrivateFunctions]),
///   )
/// }
/// ```
pub fn order_in_file(order order: List(FilePart)) -> Rule {
  create_rule(
    name: "Modules.Order",
    description: "The parts of a file are in the order of `order`.",
    check: OnModules(find_order_problems),
  )
  |> set_texts(order_setting(), map(order, format_part_key))
}

/// Makes the rule `Modules.NoModuleAndFolder`: no name is both a public
/// module and a folder of public modules, as `app/http.gleam` and
/// `app/http/`.
///
/// Returns the rule. It has no setting. It reads all modules of `src`
/// together, so its input is always all files. A module under
/// `<package>/internal/` is hidden. The main module of the package, such
/// as `app` with the folder `app/`, gets no report.
///
/// ### Add the rule <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/rules/no_module_and_folder.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/modules.{no_module_and_folder}
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The standards of a team with the rule `Modules.NoModuleAndFolder`.
/// pub fn create_shop_standards() -> Standards {
///   create_standards()
///   |> add_rule(no_module_and_folder())
/// }
/// ```
pub fn no_module_and_folder() -> Rule {
  create_rule(
    name: "Modules.NoModuleAndFolder",
    description: "No name is both a public module and a public folder.",
    check: OnModules(find_modules_and_folders),
  )
  |> set_input(AllFiles)
  |> set_allowed_inputs([AllFiles])
}

/// Makes the rule `Modules.InternalFolders`: a module under
/// `<package>/internal/` is in a folder of its job, as
/// `app/internal/codec/array`, not directly in `internal/`.
///
/// Returns the rule. It has no setting.
///
/// ### Add the rule <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/rules/internal_folders.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/modules.{internal_folders}
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The standards of a team with the rule `Modules.InternalFolders`.
/// pub fn create_shop_standards() -> Standards {
///   create_standards()
///   |> add_rule(internal_folders())
/// }
/// ```
pub fn internal_folders() -> Rule {
  create_rule(
    name: "Modules.InternalFolders",
    description: "A hidden module is in the folder of its job.",
    check: OnModules(find_modules_directly_in_internal),
  )
}

/// Makes the rule `Imports.NoNeedlessQualification`: a name from another
/// module is written without the module name when nothing clashes.
///
/// Returns the rule. It has no setting. It reports `list.map` when no
/// other name `map` could be meant. When a name of the module, such as a
/// variable `list`, hides a module name, the rule skips that module. These
/// names clash: each name that the module gives anywhere (a function, a
/// constant, a type, a constructor, a field, a label, a parameter, a
/// variable), each name that an import gives, each module name, the names
/// that Gleam always has, such as `Ok` and `Int`, and the same name from
/// another module. Its safe fix writes
/// the name without the module, and adds it to the import, with `type`
/// for a type. When no use of an `as` name stays, the fix removes the
/// `as` part, or writes `as _` when another import ends with the same name.
/// There is no fix when the import holds the name under another name, or
/// when the import holds a comment.
///
/// ### Add the rule <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/rules/no_needless_qualification.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/modules.{no_needless_qualification}
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The standards of a team with the rule `Imports.NoNeedlessQualification`.
/// pub fn create_shop_standards() -> Standards {
///   create_standards()
///   |> add_rule(no_needless_qualification())
/// }
/// ```
pub fn no_needless_qualification() -> Rule {
  create_rule(
    name: "Imports.NoNeedlessQualification",
    description: "A name is qualified only when it clashes.",
    check: OnModules(find_needless_qualifications),
  )
}

/// Makes the rule `Imports.Forbidden`: the files import no module that
/// matches a pattern of `modules`.
///
/// Returns the rule with the setting `modules`: patterns of module names,
/// in which `*` stands for one part of the name and `**` for any number
/// of parts, as `*/internal/**`. Give the rule an include to say which
/// files it checks, as the tests.
///
/// ### Add the rule <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/rules/forbidden_imports.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{set_include}
/// import dream_quality/rules/modules.{forbidden_imports}
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The standards of a team with the rule `Imports.Forbidden`.
/// pub fn create_shop_standards() -> Standards {
///   create_standards()
///   |> add_rule(
///     forbidden_imports(modules: ["*/internal/**"]) |> set_include(["test/**"]),
///   )
/// }
/// ```
pub fn forbidden_imports(modules modules: List(String)) -> Rule {
  create_rule(
    name: "Imports.Forbidden",
    description: "The files import no forbidden module.",
    check: OnModules(find_forbidden_imports),
  )
  |> set_texts(modules_setting(), modules)
}

/// Makes the rule `Files.Necessary`: a file of the list is not in the
/// package. A path that ends with `/` is a folder, which must hold a file.
/// A path with `*` is a pattern, which must match a file.
///
/// Returns the rule with the setting `paths`: the paths from the root of
/// the package. The rule reads no file. It gets the paths of the package,
/// and reports each missing path as a problem of the whole file.
///
/// ### The rules of a README <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/rules/markdown_rules.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/docs.{
///   fence_language, guide_contents, guide_example, link_target, link_text,
///   readme_extra_sections, readme_section_order, readme_sections,
///   release_note_sections,
/// }
/// import dream_quality/rules/modules.{necessary_files}
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The sections of the README of each package of the shop, in order.
/// const readme = ["What is *?", "Features", "Installation", "License"]
///
/// /// The standards of the docs of a shop.
/// pub fn get_docs_standards() -> Standards {
///   create_standards()
///   |> add_rule(
///     necessary_files(["README.md", "LICENSE", "CHANGELOG.md", "docs/guides/"]),
///   )
///   |> add_rule(readme_sections(readme))
///   |> add_rule(readme_extra_sections(readme))
///   |> add_rule(readme_section_order(readme))
///   |> add_rule(
///     release_note_sections(["Key Highlights", "What's New", "Upgrading"]),
///   )
///   |> add_rule(fence_language())
///   |> add_rule(link_text(["click here", "here", "read more"]))
///   |> add_rule(link_target())
///   |> add_rule(guide_example(["docs/guides/*.md"]))
///   |> add_rule(guide_contents(["docs/guides/*.md"]))
/// }
/// ```
pub fn necessary_files(paths: List(String)) -> Rule {
  create_rule(
    name: "Files.Necessary",
    description: "The package has each file of the list.",
    check: OnTexts(paths: [], find: find_missing_files),
  )
  |> set_texts(necessary_setting(), paths)
}

fn order_setting() -> TextsSetting {
  create_texts_setting(
    name: "order",
    description: "The parts of a file, in their order.",
    default: [],
  )
  |> set_ordered
}

fn format_part_key(part: FilePart) -> String {
  case part {
    Imports -> "imports"
    Types -> "types"
    Constants -> "constants"
    PublicFunctions -> "public_functions"
    PrivateFunctions -> "private_functions"
  }
}

fn format_part_name(part: FilePart) -> String {
  case part {
    Imports -> "an import"
    Types -> "a type"
    Constants -> "a constant"
    PublicFunctions -> "a public function"
    PrivateFunctions -> "a private function"
  }
}

fn find_order_problems(files: Files, settings: Settings) -> List(Finding) {
  let keys = get_texts(settings, order_setting())
  flat_map(get_files(files), find_order_problems_in_file(_, keys))
}

fn find_order_problems_in_file(
  file: File,
  keys: List(String),
) -> List(Finding) {
  let ranks = index_map(keys, pair_key_rank)
  let module = get_syntax(file)
  let findings =
    get_parts(module)
    |> filter_map(create_item(_, ranks))
    |> sort(compare_items)
    |> walk_items(file, latest: Error(Nil))
  case findings {
    [] -> []
    _ -> {
      let fix =
        create_order_fix(
          path: get_path(file),
          source: get_source(file),
          definitions: get_placed(module, ranks),
        )
      map(findings, add_found_fix(_, fix))
    }
  }
}

/// Each definition of the module with the rank of its part. A function
/// with `@internal` has no rank, so it can be anywhere.
fn get_placed(module: Module, ranks: List(#(String, Int))) -> List(Placed) {
  append(
    map(get_parts(module), place_part(_, ranks)),
    module.functions
      |> filter(has_internal_attribute)
      |> map(place_internal_function),
  )
}

fn place_part(part: #(Span, FilePart), ranks: List(#(String, Int))) -> Placed {
  Placed(
    span: part.0,
    rank: key_find(ranks, format_part_key(part.1)),
    is_import: part.1 == Imports,
  )
}

fn place_internal_function(definition: Definition(Function)) -> Placed {
  Placed(
    span: definition.definition.location,
    rank: Error(Nil),
    is_import: False,
  )
}

fn pair_key_rank(key: String, rank: Int) -> #(String, Int) {
  #(key, rank)
}

fn get_parts(module: Module) -> List(#(Span, FilePart)) {
  flatten([
    map(module.imports, get_import_part),
    map(module.custom_types, get_custom_type_part),
    map(module.type_aliases, get_type_alias_part),
    map(module.constants, get_constant_part),
    filter_map(module.functions, get_function_part),
  ])
}

fn get_import_part(definition: Definition(Import)) -> #(Span, FilePart) {
  #(definition.definition.location, Imports)
}

fn get_custom_type_part(
  definition: Definition(CustomType),
) -> #(Span, FilePart) {
  #(definition.definition.location, Types)
}

fn get_type_alias_part(definition: Definition(TypeAlias)) -> #(Span, FilePart) {
  #(definition.definition.location, Types)
}

fn get_constant_part(definition: Definition(Constant)) -> #(Span, FilePart) {
  #(definition.definition.location, Constants)
}

/// The part of a function. A function with `@internal` is public, but not
/// in the docs, so it has no part, and it can be anywhere.
fn get_function_part(
  definition: Definition(Function),
) -> Result(#(Span, FilePart), Nil) {
  place_function(
    definition.definition.location,
    publicity: definition.definition.publicity,
    is_internal: has_internal_attribute(definition),
  )
}

/// The part of a function: none with `@internal`, which the order does not
/// place.
fn place_function(
  span: Span,
  publicity publicity: Publicity,
  is_internal is_internal: Bool,
) -> Result(#(Span, FilePart), Nil) {
  case publicity, is_internal {
    _, True -> Error(Nil)
    Public, False -> Ok(#(span, PublicFunctions))
    _, False -> Ok(#(span, PrivateFunctions))
  }
}

fn create_item(
  part: #(Span, FilePart),
  ranks: List(#(String, Int)),
) -> Result(Item, Nil) {
  key_find(ranks, format_part_key(part.1))
  |> result_map_item(part)
}

fn result_map_item(
  rank: Result(Int, Nil),
  part: #(Span, FilePart),
) -> Result(Item, Nil) {
  case rank {
    Ok(rank) -> Ok(Item(span: part.0, part: part.1, rank:))
    Error(Nil) -> Error(Nil)
  }
}

fn compare_items(a: Item, b: Item) -> order.Order {
  compare(a.span.start, b.span.start)
}

/// Walks the items in source order and keeps the item with the highest
/// rank so far. An item with a lower rank comes too late.
fn walk_items(
  items: List(Item),
  file: File,
  latest latest: Result(Item, Nil),
) -> List(Finding) {
  case items, latest {
    [], _ -> []
    [item, ..rest], Ok(highest) if item.rank < highest.rank -> [
      create_order_finding(file, item, highest),
      ..walk_items(rest, file, latest:)
    ]
    [item, ..rest], _ -> walk_items(rest, file, latest: Ok(item))
  }
}

fn create_order_finding(
  file: File,
  item: Item,
  highest highest: Item,
) -> Finding {
  let line = get_line_number(get_source(file), highest.span.start)
  create_finding(
    file,
    at: item.span,
    message: "this is "
      <> format_part_name(item.part)
      <> ", and it comes after "
      <> format_part_name(highest.part)
      <> " at line "
      <> to_string(line)
      <> ": move it up, to the other parts of its kind",
  )
}

fn find_modules_and_folders(
  files: Files,
  _settings: Settings,
) -> List(Finding) {
  let public =
    files
    |> get_files
    |> filter(is_public_source)
  let names = map(public, get_module_name)
  filter_map(public, find_module_and_folder(_, names))
}

fn is_public_source(file: File) -> Bool {
  get_kind(file) == Source && is_public_module_name(get_module_name(file))
}

/// A module that is not under `<package>/internal/`.
fn is_public_module_name(name: String) -> Bool {
  case split(name, "/") {
    [_, "internal", ..] -> False
    _ -> True
  }
}

/// A module in a folder, with a folder of public modules of its own name.
fn has_folder_of_name(name: String, names: List(String)) -> Bool {
  string.contains(name, "/") && any(names, is_inside(_, name))
}

fn find_module_and_folder(
  file: File,
  names: List(String),
) -> Result(Finding, Nil) {
  let name = get_module_name(file)
  case has_folder_of_name(name, names) {
    True ->
      Ok(create_line_finding(
        file,
        line: 1,
        message: name
          <> " is a public module, and "
          <> name
          <> "/ is a folder of public modules: give the module or the folder another name",
      ))
    False -> Error(Nil)
  }
}

fn is_inside(other: String, folder: String) -> Bool {
  starts_with(other, folder <> "/")
}

fn find_modules_directly_in_internal(
  files: Files,
  _settings: Settings,
) -> List(Finding) {
  files
  |> get_files
  |> filter_map(find_module_directly_in_internal)
}

fn find_module_directly_in_internal(file: File) -> Result(Finding, Nil) {
  case get_kind(file), split(get_module_name(file), "/") {
    Source, [package, "internal", name] ->
      Ok(create_line_finding(
        file,
        line: 1,
        message: package
          <> "/internal/"
          <> name
          <> " is directly in internal/: move it into the folder of its job, as "
          <> package
          <> "/internal/<job>/"
          <> name,
      ))
    _, _ -> Error(Nil)
  }
}

fn find_needless_qualifications(
  files: Files,
  _settings: Settings,
) -> List(Finding) {
  flat_map(get_files(files), find_needless_qualifications_in_file)
}

fn find_needless_qualifications_in_file(file: File) -> List(Finding) {
  let module = get_syntax(file)
  let bound = map(walk_bound_names(module), get_name_text)
  let given = append(bound, map(walk_defined_names(module), get_name_text))
  let values =
    flatten([
      bound,
      map(module.functions, get_function_name),
      map(module.constants, get_constant_name),
    ])
  let modules =
    module.imports
    |> map(get_import_alias)
    |> filter(is_not_hidden(_, values))
  let taken =
    from_list(
      flatten([
        given,
        flat_map(module.imports, get_unqualified_names),
        map(modules, get_alias_text),
        prelude_names,
      ]),
    )
  let qualified =
    get_source(file)
    |> walk_qualified_names
    |> filter(is_module_alias(_, modules))
  let aliases = fold(qualified, dict.new(), add_alias)
  let found = filter(qualified, is_free(_, taken:, aliases:))
  let type_starts =
    walk_module_types(module)
    |> filter_map(get_qualified_type_start)
    |> from_list
  let fixes =
    create_import_fixes(
      path: get_path(file),
      source: get_source(file),
      imports: module.imports,
      uses: map(found, create_qualified_use(_, type_starts)),
      written: map(qualified, get_qualified_alias),
    )
  zip(found, fixes)
  |> map(create_qualification_finding(file, _, modules))
}

/// The first byte of a type that the source writes with its module.
fn get_qualified_type_start(type_: Type) -> Result(Int, Nil) {
  case type_ {
    NamedType(location:, module: Some(_), ..) -> Ok(location.start)
    _ -> Error(Nil)
  }
}

fn get_qualified_alias(qualified: QualifiedName) -> String {
  qualified.alias
}

fn create_qualified_use(
  qualified: QualifiedName,
  type_starts: Set(Int),
) -> QualifiedUse {
  QualifiedUse(
    alias: qualified.alias,
    name: qualified.name,
    at: qualified.at,
    is_type: set.contains(type_starts, qualified.at.start),
  )
}

/// Adds the module name of a qualified name to the module names of its
/// name.
fn add_alias(
  aliases: Dict(String, Set(String)),
  qualified: QualifiedName,
) -> Dict(String, Set(String)) {
  upsert(aliases, qualified.name, add_to_aliases(_, qualified.alias))
}

fn add_to_aliases(found: Option(Set(String)), alias: String) -> Set(String) {
  case found {
    Some(aliases) -> insert(aliases, alias)
    None -> from_list([alias])
  }
}

/// The names that each Gleam module has without an import.
const prelude_names = [
  "Ok", "Error", "True", "False", "Nil", "Int", "Float", "String", "Bool",
  "List", "Result", "BitArray", "UtfCodepoint",
]

fn get_import_alias(definition: Definition(Import)) -> #(String, String) {
  let import_ = definition.definition
  case import_.alias {
    Some(alias) -> #(get_assignment_text(alias), import_.module)
    None -> #(get_last_segment(import_.module), import_.module)
  }
}

fn get_function_name(definition: Definition(Function)) -> String {
  definition.definition.name
}

fn get_constant_name(definition: Definition(Constant)) -> String {
  definition.definition.name
}

/// Whether no value of the module hides the module name. A variable with the
/// name of a module makes `name.x` a field of the variable.
fn is_not_hidden(alias: #(String, String), values: List(String)) -> Bool {
  !contains(values, alias.0)
}

fn get_alias_text(alias: #(String, String)) -> String {
  alias.0
}

fn get_name_text(name: Name) -> String {
  name.text
}

fn get_unqualified_names(definition: Definition(Import)) -> List(String) {
  let import_ = definition.definition
  map(
    append(import_.unqualified_types, import_.unqualified_values),
    get_unqualified_name,
  )
}

fn get_unqualified_name(item: UnqualifiedImport) -> String {
  option.unwrap(item.alias, item.name)
}

/// Each `a.b` of the source in which `a` is a name that no dot comes
/// before. It reads the tokens, so it finds the names in patterns, guards
/// and types too.
fn walk_qualified_names(source: String) -> List(QualifiedName) {
  source
  |> glexer.new
  |> discard_whitespace
  |> discard_comments
  |> lex
  |> walk_tokens(after_dot: False, found: [])
}

fn walk_tokens(
  tokens: List(#(Token, Position)),
  after_dot after_dot: Bool,
  found found: List(QualifiedName),
) -> List(QualifiedName) {
  case tokens {
    [#(token.Name(alias), position), #(Dot, _), #(next, end), ..rest]
      if !after_dot
    ->
      walk_tokens(
        rest,
        after_dot: False,
        found: append(
          create_qualified_name(alias, next, start: position, end:),
          found,
        ),
      )
    [#(Dot, _), ..rest] -> walk_tokens(rest, after_dot: True, found:)
    [_, ..rest] -> walk_tokens(rest, after_dot: False, found:)
    [] -> reverse(found)
  }
}

/// The qualified name, or an empty list when the token after the dot is no
/// name, as in the import `gleam/list.{map}`.
fn create_qualified_name(
  alias: String,
  next: Token,
  start start: Position,
  end end: Position,
) -> List(QualifiedName) {
  case next {
    token.Name(name) | UpperName(name) -> [
      QualifiedName(
        alias:,
        name:,
        at: Span(start: start.byte_offset, end: end.byte_offset + length(name)),
      ),
    ]
    _ -> []
  }
}

fn is_module_alias(
  qualified: QualifiedName,
  modules: List(#(String, String)),
) -> Bool {
  key_find(modules, qualified.alias) |> is_ok
}

/// Whether nothing else has the name: no taken name, and no use of the
/// same name through another module.
fn is_free(
  qualified: QualifiedName,
  taken taken: Set(String),
  aliases aliases: Dict(String, Set(String)),
) -> Bool {
  !set.contains(taken, qualified.name)
  && get(aliases, qualified.name) == Ok(from_list([qualified.alias]))
}

fn create_qualification_finding(
  file: File,
  found: #(QualifiedName, Result(Fix, Nil)),
  modules modules: List(#(String, String)),
) -> Finding {
  let #(qualified, fix) = found
  let module = key_find(modules, qualified.alias) |> result.unwrap("")
  create_finding(
    file,
    at: qualified.at,
    message: qualified.alias
      <> "."
      <> qualified.name
      <> " clashes with no other name: add "
      <> qualified.name
      <> " to the import of "
      <> module
      <> ", and write "
      <> qualified.name,
  )
  |> add_found_fix(fix)
}

fn add_found_fix(finding: Finding, fix: Result(Fix, Nil)) -> Finding {
  case fix {
    Ok(found) -> add_fix(finding, found)
    Error(Nil) -> finding
  }
}

fn modules_setting() -> TextsSetting {
  create_texts_setting(
    name: "modules",
    description: "The patterns of the modules that no file may import.",
    default: [],
  )
}

fn find_forbidden_imports(files: Files, settings: Settings) -> List(Finding) {
  let patterns = get_texts(settings, modules_setting())
  flat_map(get_files(files), find_forbidden_imports_in_file(_, patterns))
}

fn find_forbidden_imports_in_file(
  file: File,
  patterns: List(String),
) -> List(Finding) {
  get_syntax(file).imports
  |> filter(is_forbidden(_, patterns))
  |> map(create_import_finding(file, _))
}

fn is_forbidden(
  definition: Definition(Import),
  patterns: List(String),
) -> Bool {
  any(patterns, is_match(_, definition.definition.module))
}

fn create_import_finding(
  file: File,
  definition: Definition(Import),
) -> Finding {
  create_finding(
    file,
    at: definition.definition.location,
    message: "this file imports "
      <> definition.definition.module
      <> ", which your standards forbid here: use a module that it may import",
  )
}

fn necessary_setting() -> TextsSetting {
  create_texts_setting(
    name: "paths",
    description: "The paths that the package must have. A / at the end is a folder, and a * is a pattern.",
    default: [],
  )
}

fn find_missing_files(texts: Texts, settings: Settings) -> List(Finding) {
  let paths = get_package_paths(texts)
  get_texts(settings, necessary_setting())
  |> filter(is_missing_path(_, paths))
  |> list.map(create_missing_file_finding)
}

/// A folder holds no file, a pattern matches no file, or the file is not
/// there.
fn is_missing_path(wanted: String, paths: List(String)) -> Bool {
  case ends_with(wanted, "/"), contains_text(wanted, "*") {
    True, _ -> !any(paths, starts_with(_, wanted))
    False, True -> !any(paths, is_match(wanted, _))
    False, False -> !contains(paths, wanted)
  }
}

fn create_missing_file_finding(wanted: String) -> Finding {
  create_file_finding(
    drop_folder_end(wanted),
    message: wanted <> " is not in the package: add it",
  )
}

fn drop_folder_end(path: String) -> String {
  case ends_with(path, "/") {
    True -> drop_end(path, 1)
    False -> path
  }
}
