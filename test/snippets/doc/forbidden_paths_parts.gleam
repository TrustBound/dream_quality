import dream_quality/rules/git.{
  type ForbiddenPaths, type LetterCase, AnyCase, create_forbidden_paths,
  get_allowed_patterns, get_path_case, get_patterns, set_allowed_paths,
  set_path_case,
}

/// Keys with the extension in any case, as `deploy.PEM`, but not the keys
/// of the tests.
pub fn create_key_paths() -> ForbiddenPaths {
  create_forbidden_paths(patterns: ["**/*.pem"])
  |> set_allowed_paths(patterns: ["test/**/*.pem"])
  |> set_path_case(AnyCase)
}

/// The patterns of the paths, the allowed patterns, and their case.
pub fn get_key_path_parts() -> #(List(String), List(String), LetterCase) {
  let paths = create_key_paths()
  #(get_patterns(paths), get_allowed_patterns(paths), get_path_case(paths))
}
