import dream_quality/rules/git.{
  type ForbiddenPaths, create_forbidden_paths, forbidden_files,
  forbidden_files_ignored, set_allowed_paths,
}
import dream_quality/standards.{type Standards, add_rule, create_standards}

/// The secret files of a team: environment files and keys. The example of
/// the environment, and the keys of the tests, may be in Git.
pub fn get_secret_paths() -> ForbiddenPaths {
  create_forbidden_paths(patterns: [
    "**/.env", "**/.env.*", "**/*.pem", "**/*.key", "**/*.p12",
  ])
  |> set_allowed_paths(patterns: [
    "**/.env.example", "test/**/*.pem", "test/**/*.key", "test/**/*.p12",
  ])
}

/// The standards of the team: no secret file is in Git, and Git ignores
/// them.
pub fn get_secret_standards() -> Standards {
  create_standards()
  |> add_rule(forbidden_files(get_secret_paths()))
  |> add_rule(forbidden_files_ignored(get_secret_paths()))
}
