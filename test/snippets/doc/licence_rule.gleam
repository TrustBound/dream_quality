import dream_quality.{
  type Finding, type Rule, type Settings, type TextFile, type Texts, OnTexts,
  create_rule, create_text_finding, get_text, get_text_files, get_text_path,
  get_text_paths,
}
import gleam/list.{filter_map}
import gleam/string.{starts_with}

/// Reports a LICENCE file whose first line does not name the licence.
pub fn licence_named() -> Rule {
  create_rule(
    name: "Package.LicenceNamed",
    description: "The first line of LICENCE names the licence.",
    check: OnTexts(paths: ["LICENCE"], find: find_unnamed),
  )
}

/// The files that the rule reads: ["LICENCE"].
pub fn get_licence_paths() -> List(String) {
  get_text_paths(licence_named())
}

fn find_unnamed(texts: Texts, _settings: Settings) -> List(Finding) {
  filter_map(get_text_files(texts), check_first_line)
}

fn check_first_line(file: TextFile) -> Result(Finding, Nil) {
  case starts_with(get_text(file), "Apache License") {
    True -> Error(Nil)
    False ->
      Ok(create_text_finding(
        file,
        line: 1,
        message: get_text_path(file) <> " does not start with Apache License",
      ))
  }
}
