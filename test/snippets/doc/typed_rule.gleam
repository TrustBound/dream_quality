import dream_quality.{
  type File, type Files, type Finding, type Rule, type Settings, OnTypes,
  create_finding, create_rule, get_files, get_module_name, get_syntax,
  is_types_check,
}
import dream_quality/types.{
  type PublicFunction, type PublicTypes, get_function, is_prelude_type,
}
import glance.{type Definition, type Function}
import gleam/list.{filter, flat_map, map}
import gleam/option.{None, Some}
import gleam/string.{ends_with}

/// A rule that reads types: a public function whose name ends in `_total`
/// does not return a `Float`. The compiler gives the type that the
/// function returns also when the code does not write it.
pub fn no_float_total_result() -> Rule {
  create_rule(
    name: "Shop.NoFloatTotalResult",
    description: "A function that gives a total does not return a Float.",
    check: OnTypes(find_float_results),
  )
}

/// True: the command asks the compiler for the types only when such a rule
/// is on.
pub fn is_float_total_types_check() -> Bool {
  is_types_check(no_float_total_result())
}

fn find_float_results(
  files: Files,
  types types: PublicTypes,
  settings _settings: Settings,
) -> List(Finding) {
  flat_map(get_files(files), find_in_file(_, types))
}

fn find_in_file(file: File, types: PublicTypes) -> List(Finding) {
  get_syntax(file).functions
  |> filter(returns_float_total(_, file:, types:))
  |> map(create_float_finding(_, file))
}

/// A private function is not in the types, so it is never reported.
fn returns_float_total(
  function: Definition(Function),
  file file: File,
  types types: PublicTypes,
) -> Bool {
  let name = function.definition.name
  case get_function(types, module: get_module_name(file), name:) {
    Some(public) -> is_float_total(name, public)
    None -> False
  }
}

fn create_float_finding(function: Definition(Function), file: File) -> Finding {
  create_finding(
    file,
    at: function.definition.location,
    message: function.definition.name
      <> " returns a Float: give the cents as an Int",
  )
}

fn is_float_total(name: String, public: PublicFunction) -> Bool {
  ends_with(name, "_total") && is_prelude_type(public.return, "Float")
}
