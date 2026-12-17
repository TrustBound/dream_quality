import dream_quality/sample.{
  type Mismatch, create_expected_file_problem, create_sample, run_rule,
  validate_problems,
}
import snippets/doc/necessary_file.{necessary_files}

/// Checks that the rule reports the files that a package with only a
/// README.md does not have.
pub fn validate_missing_files() -> Result(Nil, Mismatch) {
  create_sample(path: "README.md", source: "# Shop\n")
  |> run_rule(necessary_files())
  |> validate_problems([
    create_expected_file_problem(
      path: "CHANGELOG.md",
      message: "CHANGELOG.md does not exist: add it",
    ),
    create_expected_file_problem(
      path: "LICENSE",
      message: "LICENSE does not exist: add it",
    ),
  ])
}
