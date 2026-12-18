import dream_quality.{
  type Finding, type Rule, type Settings, type Texts, OnTexts,
  create_file_finding, create_rule, get_paths, is_text_check,
}
import gleam/list.{contains, filter, map}

/// Reports each file of the list that the package does not have.
pub fn necessary_files() -> Rule {
  create_rule(
    name: "Package.NecessaryFiles",
    description: "The package has a README.md, a LICENSE and a CHANGELOG.md.",
    check: OnTexts(paths: [], find: find_missing_files),
  )
}

/// True: the rule reads no text, but its check is a check of texts, so it
/// gets the paths of the package.
pub fn is_necessary_files_text_check() -> Bool {
  is_text_check(necessary_files())
}

fn find_missing_files(texts: Texts, _settings: Settings) -> List(Finding) {
  let there = get_paths(texts)
  ["README.md", "LICENSE", "CHANGELOG.md"]
  |> filter(is_missing(_, there))
  |> map(create_missing_finding)
}

fn is_missing(path: String, there: List(String)) -> Bool {
  !contains(there, path)
}

fn create_missing_finding(path: String) -> Finding {
  create_file_finding(path, message: path <> " does not exist: add it")
}
