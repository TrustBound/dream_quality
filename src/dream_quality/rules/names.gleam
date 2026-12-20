//// Optional rules about names. No rule is on until a team adds it to its
//// standards.

import dream_quality.{
  type File, type Files, type Finding, type IntSetting, type Rule, type Settings,
  type TextsSetting, AllFiles, OnModules, Source, create_finding,
  create_int_setting, create_pattern_setting, create_rule, create_texts_setting,
  get_files, get_int, get_kind, get_module_name, get_syntax, get_texts,
  set_allowed_inputs, set_input, set_int, set_texts,
}
import dream_quality/internal/naming/verb_names.{Table, find_verb_problems}
import dream_quality/internal/syntax/calls.{
  type CallSite, type ImportTable, type Target, create_import_table,
  get_call_site, get_last_segment, get_target, is_external_attribute, is_listed,
}
import dream_quality/internal/syntax/names.{
  type Name, split_words, walk_bound_names, walk_given_names,
}
import dream_quality/internal/syntax/tree.{walk_function_expressions}
import glance.{
  type Definition, type Function, Expression, FieldAccess, FunctionParameter,
  Named, NamedType, Public, Variable,
}
import gleam/int.{to_string}
import gleam/list.{
  any, contains, filter, filter_map, find, flat_map, length, map, unique,
}
import gleam/option.{Some}
import gleam/result.{try}
import gleam/string.{join, split_once, starts_with}

/// Makes the rule `Naming.NoModulePrefix`: the name of a public function does
/// not start with the last part of the module name and `_`. In `shop/cart`,
/// `cart_total` breaks the rule, and `get_total` does not. The rule checks
/// only source modules, skips external functions, and allows a name with
/// `_to_`, such as `cart_to_json`.
///
/// Returns the rule. It has no setting.
///
/// ### Pick your rules <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/pick_rules.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{type Rule}
/// import dream_quality/rules/code.{
///   few_parameters, no_error_discard, no_nested_case,
/// }
/// import dream_quality/rules/names.{no_module_prefix}
///
/// /// What one team picked, with its own numbers. Leave out each rule that
/// /// your team does not want.
/// pub fn get_rules() -> List(Rule) {
///   [
///     no_nested_case(max_depth: 2),
///     no_error_discard(),
///     no_module_prefix(),
///     few_parameters(max_unlabelled: 3),
///   ]
/// }
/// ```
pub fn no_module_prefix() -> Rule {
  create_rule(
    name: "Naming.NoModulePrefix",
    description: "A public function name does not start with the module name.",
    check: OnModules(find_module_prefixes),
  )
}

/// Makes the rule `Naming.NoPropertyWithoutGet`: a public function that only
/// reads one field of its one parameter starts with a verb, as in
/// `get_cookie_name`, not `cookie_name`.
///
/// Returns the rule. It has no setting. It reports a public function in
/// `src` named `{type}_{field}` whose one parameter has the type `{Type}`,
/// and whose whole body reads that field of the parameter.
///
/// ### Add the rule <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/rules/no_property_without_get.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/names.{no_property_without_get}
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The standards of a team with the rule `Naming.NoPropertyWithoutGet`.
/// pub fn create_shop_standards() -> Standards {
///   create_standards()
///   |> add_rule(no_property_without_get())
/// }
/// ```
pub fn no_property_without_get() -> Rule {
  create_rule(
    name: "Naming.NoPropertyWithoutGet",
    description: "A function that reads a field starts with get_.",
    check: OnModules(find_properties_without_get),
  )
}

/// Makes the rule `Naming.BannedWords`: no name that the code gives has a
/// word on the list `words`.
///
/// Returns the rule with the setting `words`, in lower case, such as `req`
/// or `ctx`. The rule splits each name into words at `_` and at each upper
/// case letter, so `req_body` and `ReqBody` both have the word `req`. It
/// checks the names of functions, parameters, labels, variables, constants,
/// types, constructors, fields, type parameters and import aliases. It
/// does not check names that the code only uses.
///
/// ### Add the rule <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/rules/banned_words.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/names.{banned_words}
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The standards of a team with the rule `Naming.BannedWords`.
/// pub fn create_shop_standards() -> Standards {
///   create_standards()
///   |> add_rule(banned_words(words: ["ctx", "req"]))
/// }
/// ```
pub fn banned_words(words words: List(String)) -> Rule {
  create_rule(
    name: "Naming.BannedWords",
    description: "No name has a banned word.",
    check: OnModules(find_banned_words),
  )
  |> set_texts(words_setting(), words)
}

/// Makes the rule `Naming.BannedFirstWords`: no function name starts with a
/// word on the list `words`, such as `process_` in `process_order`.
///
/// Returns the rule with the setting `words`, in lower case. A name of one
/// word, such as `process`, gets no report, because it can be a noun.
///
/// ### Add the rule <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/rules/banned_first_words.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/names.{banned_first_words}
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The standards of a team with the rule `Naming.BannedFirstWords`.
/// pub fn create_shop_standards() -> Standards {
///   create_standards()
///   |> add_rule(banned_first_words(words: ["handle", "process"]))
/// }
/// ```
pub fn banned_first_words(words words: List(String)) -> Rule {
  create_rule(
    name: "Naming.BannedFirstWords",
    description: "No function name starts with a banned word.",
    check: OnModules(find_banned_first_words),
  )
  |> set_texts(first_words_setting(), words)
}

/// Makes the rule `Naming.NoGetFromStorage`: a function that starts with
/// `get_` calls no function on the list `storage`.
///
/// Returns the rule with the setting `storage`: the functions that read
/// storage, such as a database or a file. An entry is a function,
/// `simplifile.read`, or all functions of a module, `simplifile`. The rule
/// looks at the calls in the body of the function itself, not at the
/// functions that it calls.
///
/// ### Add the rule <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/rules/no_get_from_storage.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/names.{no_get_from_storage}
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The standards of a team with the rule `Naming.NoGetFromStorage`.
/// pub fn create_shop_standards() -> Standards {
///   create_standards()
///   |> add_rule(no_get_from_storage(storage: ["simplifile"]))
/// }
/// ```
pub fn no_get_from_storage(storage storage: List(String)) -> Rule {
  create_rule(
    name: "Naming.NoGetFromStorage",
    description: "A get_ function reads no storage.",
    check: OnModules(find_gets_from_storage),
  )
  |> set_texts(storage_setting(), storage)
}

/// Makes the rule `Naming.MaxNameWords`: a name has at most `max_words` words.
///
/// Returns the rule with the setting `max_words`, at least 1. The rule
/// splits a name into words as `Naming.BannedWords` does, and checks the
/// same names.
///
/// ### Add the rule <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/rules/max_name_words.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/names.{max_name_words}
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The standards of a team with the rule `Naming.MaxNameWords`.
/// pub fn create_shop_standards() -> Standards {
///   create_standards()
///   |> add_rule(max_name_words(max_words: 3))
/// }
/// ```
pub fn max_name_words(max_words max_words: Int) -> Rule {
  create_rule(
    name: "Naming.MaxNameWords",
    description: "A name has at most `max_words` words.",
    check: OnModules(find_long_names),
  )
  |> set_int(max_words_setting(), max_words)
}

/// Makes the rule `Naming.ListedVerb`: each function, public or private, starts
/// with a verb of your table, or is named as the value that it gives. The table
/// comes from your standards: the tool has no verbs of its own.
///
/// A function with no listed verb is named as its value when three things
/// are true, and the rule reports it when the tool is sure that one is not:
///
/// 1. It gives one type that is not a `Result`, an `Option` or a `List`.
/// 2. Its name ends with the last word of that type, as
///    `max_depth_setting` for `IntSetting`, or the type is on the list
///    `named_types`: a type whose values hold their own names, such as a
///    rule named `NoNestedCase` made by `no_nested_case`.
/// 3. No function of the package gives the same type with a verb, except
///    the general maker of the type: a verb of the table that ends with `*`,
///    with the name of the type as its noun, such as `create_rule` for
///    `Rule` when `create_*` is a verb, and a function whose first
///    parameter has the type that it gives, such as `set_why`, which takes
///    a rule and gives it back changed.
///
/// The rule reads all modules under `src`, so its input is always
/// `AllFiles`. It leaves to a reader what it cannot prove: `main`, a name
/// of one word, a function with no parameter, a function with no written
/// return type, and a type alias, a type of another package or a type
/// variable. A reader also checks that such a function only makes its
/// value. The rule does not check the words in front of the last word of
/// the type, so a name such as `read_hidden_modules` for `HiddenModules`
/// passes when no other function gives that type with a verb. To report
/// such a verb, list it in `Naming.BannedFirstWords`.
///
/// Returns the rule with the settings `verbs`, patterns of the whole name
/// such as `create_*` or `*_to_*`, and `named_types`.
///
/// ### Add the rule <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/rules/listed_verb.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/names.{listed_verb}
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The standards of a team with the rule `Naming.ListedVerb`.
/// pub fn create_shop_standards() -> Standards {
///   create_standards()
///   |> add_rule(
///     listed_verb(verbs: ["create_*", "get_*", "set_*", "*_to_*"], named_types: [
///       "Rule",
///     ]),
///   )
/// }
/// ```
pub fn listed_verb(
  verbs verbs: List(String),
  named_types named_types: List(String),
) -> Rule {
  create_rule(
    name: "Naming.ListedVerb",
    description: "Each function starts with a listed verb, or is named as its value.",
    check: OnModules(find_unlisted_verbs),
  )
  |> set_input(AllFiles)
  |> set_allowed_inputs([AllFiles])
  |> set_texts(verbs_setting(), verbs)
  |> set_texts(named_types_setting(), named_types)
}

fn find_module_prefixes(files: Files, _settings: Settings) -> List(Finding) {
  list.flat_map(get_files(files), find_module_prefixes_in_file)
}

fn find_module_prefixes_in_file(file: File) -> List(Finding) {
  case get_kind(file) {
    Source -> find_module_prefixes_in_source(file)
    _ -> []
  }
}

fn find_module_prefixes_in_source(file: File) -> List(Finding) {
  let module_name = get_last_segment(get_module_name(file))
  get_syntax(file).functions
  |> list.filter(is_reported_name(_, module_name))
  |> map(create_prefix_finding(
    file: file,
    definition: _,
    module_name: module_name,
  ))
}

fn is_reported_name(
  definition: Definition(Function),
  module_name: String,
) -> Bool {
  is_public_gleam_function(definition)
  && has_module_prefix(definition.definition.name, module_name)
}

fn is_public_gleam_function(definition: Definition(Function)) -> Bool {
  definition.definition.publicity == Public
  && !any(definition.attributes, is_external_attribute)
}

fn has_module_prefix(name: String, module_name: String) -> Bool {
  starts_with(name, module_name <> "_") && !string.contains(name, "_to_")
}

fn create_prefix_finding(
  file file: File,
  definition definition: Definition(Function),
  module_name module_name: String,
) -> Finding {
  create_finding(
    file,
    at: definition.definition.location,
    message: "the function name starts with the module name "
      <> module_name
      <> ": remove it, or name the module after its subject",
  )
}

fn find_properties_without_get(
  files: Files,
  _settings: Settings,
) -> List(Finding) {
  files
  |> get_files
  |> filter(is_source)
  |> flat_map(find_properties_in_file)
}

fn is_source(file: File) -> Bool {
  get_kind(file) == Source
}

fn find_properties_in_file(file: File) -> List(Finding) {
  get_syntax(file).functions
  |> filter(is_public_gleam_function)
  |> filter_map(find_property(file, _))
}

fn find_property(
  file: File,
  definition: Definition(Function),
) -> Result(Finding, Nil) {
  let function = definition.definition
  case function.parameters, function.body {
    [
      FunctionParameter(
        name: Named(parameter),
        type_: Some(NamedType(name: type_name, ..)),
        ..,
      ),
    ],
      [Expression(FieldAccess(container: Variable(name:, ..), label:, ..))]
      if name == parameter
    -> find_property_name_problem(file, function, type_name:, field: label)
    _, _ -> Error(Nil)
  }
}

fn find_property_name_problem(
  file: File,
  function: Function,
  type_name type_name: String,
  field field: String,
) -> Result(Finding, Nil) {
  let property = join(split_words(type_name), "_") <> "_" <> field
  case function.name == property {
    True ->
      Ok(create_finding(
        file,
        at: function.location,
        message: function.name
          <> " only reads the field "
          <> field
          <> " of a "
          <> type_name
          <> ": name it get_"
          <> property,
      ))
    False -> Error(Nil)
  }
}

fn words_setting() -> TextsSetting {
  create_texts_setting(
    name: "words",
    description: "The words that no name may have, in lower case.",
    default: [],
  )
}

fn find_banned_words(files: Files, settings: Settings) -> List(Finding) {
  let words = get_texts(settings, words_setting())
  flat_map(get_files(files), find_banned_words_in_file(_, words))
}

fn find_banned_words_in_file(file: File, words: List(String)) -> List(Finding) {
  get_syntax(file)
  |> walk_given_names
  |> unique
  |> filter_map(find_banned_word(file, _, words))
}

fn find_banned_word(
  file: File,
  name: Name,
  words words: List(String),
) -> Result(Finding, Nil) {
  use word <- try(find(split_words(name.text), contains(words, _)))
  Ok(create_finding(
    file,
    at: name.at,
    message: "the name "
      <> name.text
      <> " has the word "
      <> word
      <> ", which your standards ban: rename it",
  ))
}

fn first_words_setting() -> TextsSetting {
  create_texts_setting(
    name: "words",
    description: "The words that no function name may start with, in lower case.",
    default: [],
  )
}

fn find_banned_first_words(files: Files, settings: Settings) -> List(Finding) {
  let words = get_texts(settings, first_words_setting())
  flat_map(get_files(files), find_banned_first_words_in_file(_, words))
}

fn find_banned_first_words_in_file(
  file: File,
  words: List(String),
) -> List(Finding) {
  get_syntax(file).functions
  |> filter_map(find_banned_first_word(file, _, words))
}

fn find_banned_first_word(
  file: File,
  definition: Definition(Function),
  words words: List(String),
) -> Result(Finding, Nil) {
  let function = definition.definition
  case split_once(function.name, "_") {
    Ok(#(first, rest)) if rest != "" ->
      find_first_word_problem(file, function, first, words)
    Ok(_) | Error(Nil) -> Error(Nil)
  }
}

fn find_first_word_problem(
  file: File,
  function: Function,
  first first: String,
  words words: List(String),
) -> Result(Finding, Nil) {
  case contains(words, first) {
    True ->
      Ok(create_finding(
        file,
        at: function.location,
        message: function.name
          <> " starts with "
          <> first
          <> ", which your standards ban as a first word: start it with a verb that names the job",
      ))
    False -> Error(Nil)
  }
}

fn storage_setting() -> TextsSetting {
  create_texts_setting(
    name: "storage",
    description: "The functions and the modules that read storage.",
    default: [],
  )
}

fn find_gets_from_storage(files: Files, settings: Settings) -> List(Finding) {
  let storage = get_texts(settings, storage_setting())
  flat_map(get_files(files), find_gets_from_storage_in_file(_, storage))
}

fn find_gets_from_storage_in_file(
  file: File,
  storage: List(String),
) -> List(Finding) {
  let module = get_syntax(file)
  let table = create_import_table(module, walk_bound_names(module))
  module.functions
  |> filter(is_get_name)
  |> filter_map(find_get_from_storage(file, _, table:, storage:))
}

fn is_get_name(definition: Definition(Function)) -> Bool {
  starts_with(definition.definition.name, "get_")
}

fn find_get_from_storage(
  file: File,
  definition: Definition(Function),
  table table: ImportTable,
  storage storage: List(String),
) -> Result(Finding, Nil) {
  let function = definition.definition
  use target <- try(
    walk_function_expressions(definition)
    |> filter_map(get_call_site)
    |> filter_map(get_site_target(_, table))
    |> find(is_listed(_, storage, separator: ".")),
  )
  Ok(create_finding(
    file,
    at: function.location,
    message: function.name
      <> " calls "
      <> target.module
      <> "."
      <> target.name
      <> ", which is on your list of storage: start the name with the verb that your standards give for storage",
  ))
}

fn get_site_target(site: CallSite, table: ImportTable) -> Result(Target, Nil) {
  get_target(table, site.function)
}

fn max_words_setting() -> IntSetting {
  create_int_setting(
    name: "max_words",
    description: "The most words in one name.",
    default: 1,
    minimum: 1,
  )
}

fn find_long_names(files: Files, settings: Settings) -> List(Finding) {
  let most = get_int(settings, max_words_setting())
  flat_map(get_files(files), find_long_names_in_file(_, most))
}

fn find_long_names_in_file(file: File, most: Int) -> List(Finding) {
  get_syntax(file)
  |> walk_given_names
  |> unique
  |> filter_map(find_long_name(file, _, most))
}

fn find_long_name(
  file: File,
  name: Name,
  most most: Int,
) -> Result(Finding, Nil) {
  let count = length(split_words(name.text))
  case count > most {
    True ->
      Ok(create_finding(
        file,
        at: name.at,
        message: name.text
          <> " has "
          <> to_string(count)
          <> " words, the most is "
          <> to_string(most)
          <> ": leave out what the context already says",
      ))
    False -> Error(Nil)
  }
}

fn verbs_setting() -> TextsSetting {
  create_pattern_setting(
    name: "verbs",
    description: "The verbs of your table, as patterns of the whole name, such as `create_*` or `*_to_*`.",
    default: [],
  )
}

fn named_types_setting() -> TextsSetting {
  create_texts_setting(
    name: "named_types",
    description: "The types whose values hold their own names, such as `Rule`.",
    default: [],
  )
}

fn find_unlisted_verbs(files: Files, settings: Settings) -> List(Finding) {
  find_verb_problems(
    get_files(files),
    Table(
      verbs: get_texts(settings, verbs_setting()),
      named_types: get_texts(settings, named_types_setting()),
    ),
  )
}
