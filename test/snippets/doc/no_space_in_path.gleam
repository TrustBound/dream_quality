import dream_quality.{
  type File, type Files, type Finding, type Rule, type Settings, OnModules,
  create_line_finding, create_rule, get_files, get_path,
}
import gleam/list.{filter, map}
import gleam/string.{contains}

/// A rule that reads the path of each file: no path holds a space.
pub fn no_space_in_path() -> Rule {
  create_rule(
    name: "Team.NoSpaceInPath",
    description: "A file path holds no space.",
    check: OnModules(find_spaces),
  )
}

fn find_spaces(files: Files, _settings: Settings) -> List(Finding) {
  get_files(files)
  |> filter(has_space)
  |> map(create_line_finding(_, line: 1, message: "rename the file"))
}

fn has_space(file: File) -> Bool {
  contains(get_path(file), " ")
}
