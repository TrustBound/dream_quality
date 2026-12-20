import dream_quality.{
  type FileOutcome, type RuleProblem, CheckedFile, UncheckedFile,
  run_rules_on_package, validate_rules,
}
import dream_quality/rules/code.{no_nested_case}
import gleam/result.{map}

/// Lints one file. A rule with the input `AllFiles` also sees a second
/// file, which reports nothing.
pub fn lint_with_unchecked(
  checked: String,
  unchecked: String,
) -> Result(List(FileOutcome), List(RuleProblem)) {
  use rules <- map(validate_rules([no_nested_case(max_depth: 1)]))
  let outcome =
    run_rules_on_package(
      [
        CheckedFile(read_path: checked, report_path: checked, skipped_rules: []),
        UncheckedFile(read_path: unchecked, report_path: unchecked),
      ],
      rules,
    )
  outcome.files
}
