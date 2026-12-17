import dream_quality.{
  type Files, type Finding, type Rule, type Settings, AllFiles, OnModules,
  create_line_finding, create_rule, get_files, set_allowed_inputs, set_input,
}
import gleam/list.{length}

/// A rule that needs the whole package: it has at most 50 modules. One
/// file alone cannot answer that, so the rule allows only `AllFiles`.
pub fn few_modules() -> Rule {
  create_rule(
    name: "Team.FewModules",
    description: "The package has at most 50 modules.",
    check: OnModules(find_too_many_modules),
  )
  |> set_input(AllFiles)
  |> set_allowed_inputs([AllFiles])
}

fn find_too_many_modules(files: Files, _settings: Settings) -> List(Finding) {
  let modules = get_files(files)
  case length(modules) > 50, modules {
    True, [first, ..] -> [
      create_line_finding(first, line: 1, message: "split the package"),
    ]
    _, _ -> []
  }
}
