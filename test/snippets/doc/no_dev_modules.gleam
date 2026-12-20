import dream_quality.{
  type File, type Files, type Finding, type Rule, type Settings, AllFiles, Dev,
  OnModules, create_line_finding, create_rule, get_files, get_kind, set_input,
}
import gleam/list.{filter, map}

/// A rule that reports each module under `dev`, once over all files.
pub fn no_dev_modules() -> Rule {
  create_rule(
    name: "Team.NoDevModules",
    description: "The package has no modules under dev.",
    check: OnModules(find_dev_modules),
  )
  |> set_input(AllFiles)
}

fn find_dev_modules(files: Files, _settings: Settings) -> List(Finding) {
  get_files(files)
  |> filter(is_dev_module)
  |> map(create_line_finding(_, line: 1, message: "move it to src"))
}

fn is_dev_module(file: File) -> Bool {
  get_kind(file) == Dev
}
