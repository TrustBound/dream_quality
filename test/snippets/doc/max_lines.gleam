import dream_quality.{
  type File, type Files, type Finding, type IntSetting, type Rule, type Settings,
  OnModules, create_int_setting, create_line_finding, create_rule, get_files,
  get_int, get_source, set_int,
}
import gleam/list.{flat_map, length}
import gleam/string.{split}

/// A rule with a setting: a module has at most `most` lines. The check
/// reads back the value that the rule set.
pub fn max_lines(most most: Int) -> Rule {
  create_rule(
    name: "Team.MaxLines",
    description: "A module is short enough to read.",
    check: OnModules(find_long_modules),
  )
  |> set_int(most_setting(), most)
}

fn most_setting() -> IntSetting {
  create_int_setting(
    name: "most",
    description: "The most lines in one module.",
    default: 400,
    minimum: 1,
  )
}

fn find_long_modules(files: Files, settings: Settings) -> List(Finding) {
  let most = get_int(settings, most_setting())
  flat_map(get_files(files), find_long_module(_, most))
}

fn find_long_module(file: File, most: Int) -> List(Finding) {
  let count = length(split(get_source(file), "\n"))
  case count > most {
    True -> [create_line_finding(file, line: most + 1, message: "split it")]
    False -> []
  }
}
