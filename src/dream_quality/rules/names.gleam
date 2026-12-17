//// Optional rules about names. No rule is on until a team adds it to its
//// standards.

import dream_quality.{
  type File, type Files, type Finding, type Rule, type Settings, OnModules,
  Source, create_finding, create_rule, get_files, get_kind, get_module_name,
  get_syntax,
}
import glance.{type Attribute, type Definition, type Function, Public}
import gleam/list
import gleam/string

/// Makes the rule `Naming.NoModulePrefix`: the name of a public function does
/// not start with the last part of the module name and `_`. In `shop/cart`,
/// `cart_total` breaks the rule, and `get_total` does not. The rule checks
/// only source modules, skips external functions, and allows a name with
/// `_to_`, such as `cart_to_json`.
///
/// Returns the rule. It has no setting.
///
/// ### Pick the optional rules <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/pick_rules.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{type Rule}
/// import dream_quality/rules/code.{
///   few_parameters, no_error_discard, no_nested_case,
/// }
/// import dream_quality/rules/names.{no_module_prefix}
///
/// /// The optional rules of the tool, with one `case` allowed inside another,
/// /// and at most three parameters without a label.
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
  |> list.map(create_prefix_finding(
    file: file,
    definition: _,
    module_name: module_name,
  ))
}

fn get_last_segment(name: String) -> String {
  case string.split_once(name, "/") {
    Ok(#(_, rest)) -> get_last_segment(rest)
    Error(Nil) -> name
  }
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
  && !list.any(definition.attributes, is_external)
}

fn is_external(attribute: Attribute) -> Bool {
  attribute.name == "external"
}

fn has_module_prefix(name: String, module_name: String) -> Bool {
  string.starts_with(name, module_name <> "_") && !string.contains(name, "_to_")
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
