import dream_quality.{
  type File, type Files, type Finding, type IntSetting, type Rule, type Settings,
  OnModules, create_finding, create_int_setting, create_rule, get_files, get_int,
  get_syntax, set_int, set_severity,
}
import dream_quality/severity.{Warn}
import glance.{type Definition, type Function, Public}
import gleam/list.{filter, flat_map, map}
import gleam/string.{length}

/// A rule with a setting, as a warning: a public function name has at most
/// `max_length` characters. The setting is a labelled argument, and the check reads the
/// same value back.
pub fn long_function_name(max_length max_length: Int) -> Rule {
  create_rule(
    name: "Team.LongFunctionName",
    description: "A public function name is short enough to read at a glance.",
    check: OnModules(find_long_names),
  )
  |> set_int(max_length_setting(), max_length)
  |> set_severity(Warn)
}

fn max_length_setting() -> IntSetting {
  create_int_setting(
    name: "max_length",
    description: "The most characters in a public function name.",
    default: 30,
    minimum: 1,
  )
}

fn find_long_names(files: Files, settings: Settings) -> List(Finding) {
  let max_length = get_int(settings, max_length_setting())
  flat_map(get_files(files), find_long_names_in_file(_, max_length))
}

fn find_long_names_in_file(file: File, max_length: Int) -> List(Finding) {
  get_syntax(file).functions
  |> filter(is_long_public_name(_, max_length))
  |> map(create_long_name_finding(file, _))
}

fn is_long_public_name(
  definition: Definition(Function),
  max_length: Int,
) -> Bool {
  let function = definition.definition
  function.publicity == Public && length(function.name) > max_length
}

fn create_long_name_finding(
  file: File,
  definition: Definition(Function),
) -> Finding {
  create_finding(
    file,
    at: definition.definition.location,
    message: "shorten the function name",
  )
}
