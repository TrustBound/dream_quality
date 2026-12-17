import dream_quality.{
  type File, type Files, type Finding, type Rule, type Settings, OnModules,
  create_line_finding, create_rule, get_files, get_path,
}
import gleam/list
import gleam/string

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
  |> list.filter(has_space)
  |> list.map(create_line_finding(_, line: 1, message: "rename the file"))
}

fn has_space(file: File) -> Bool {
  string.contains(get_path(file), " ")
}
