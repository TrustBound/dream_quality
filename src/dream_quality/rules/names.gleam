//// General rules about names. No rule here is on until a team adds it to
//// its standards.

import dream_quality.{
  type File, type Files, type Finding, type Rule, type Settings, OnModules,
  Source, create_finding, create_rule, get_files, get_kind, get_module_name,
  get_syntax,
}
import glance.{type Attribute, type Definition, type Function, Public}
import gleam/list
import gleam/string

/// Makes the rule.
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
