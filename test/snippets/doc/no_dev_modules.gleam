import dream_quality.{
  type File, type FileFinding, type Files, type Rule, type Settings, AllFiles,
  Dev, FileFinding, Finding, create_rule, get_files, get_snapshot, set_scope,
}
import glance.{Span}
import gleam/list

/// A rule that reports each module under `dev`, once over all files.
pub fn no_dev_modules() -> Rule {
  create_rule(
    name: "Team.NoDevModules",
    description: "The package has no modules under dev.",
    standards_url: "https://example.com/standards#no-dev-modules",
    check: get_dev_findings,
  )
  |> set_scope(AllFiles)
}

fn get_dev_findings(files: Files, _settings: Settings) -> List(FileFinding) {
  get_files(files)
  |> list.filter(is_dev_module)
  |> list.map(create_dev_finding)
}

fn is_dev_module(file: File) -> Bool {
  get_snapshot(file).kind == Dev
}

fn create_dev_finding(file: File) -> FileFinding {
  FileFinding(
    file: file,
    finding: Finding(span: Span(start: 0, end: 0), message: "move it to src"),
  )
}
