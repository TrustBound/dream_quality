import dream_standards.{
  type FileFinding, type Files, type Finding, type IntSetting,
  type ModuleSnapshot, type Rule, type Settings, Finding, create_int_setting,
  create_rule, get_file_findings, get_int, set_int, set_severity,
}
import dream_standards/severity.{Warn}
import glance.{type Definition, type Function, Definition, Public}
import gleam/list
import gleam/string

/// A rule of your own, with a setting: a public function name has at most
/// `max_length` characters. The setting is a labelled argument, and the
/// check reads the same value back.
pub fn long_function_name(max_length max_length: Int) -> Rule {
  create_rule(
    name: "Team.LongFunctionName",
    description: "A public function name is short enough to read at a glance.",
    standards_url: "https://example.com/standards#long-function-name",
    check: get_long_name_findings,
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

fn get_long_name_findings(
  files: Files,
  settings: Settings,
) -> List(FileFinding) {
  let max_length = get_int(settings, max_length_setting())
  get_file_findings(files, get_long_names_in_module(_, max_length))
}

fn get_long_names_in_module(
  snapshot: ModuleSnapshot,
  max_length: Int,
) -> List(Finding) {
  list.filter_map(snapshot.ast.functions, get_long_name_finding(_, max_length))
}

fn get_long_name_finding(
  definition: Definition(Function),
  max_length: Int,
) -> Result(Finding, Nil) {
  let Definition(definition: function, ..) = definition
  case function.publicity, string.length(function.name) > max_length {
    Public, True -> Ok(Finding(function.location, "shorten the function name"))
    _, _ -> Error(Nil)
  }
}
