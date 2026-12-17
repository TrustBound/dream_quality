import dream_quality.{
  type FileOutcome, CheckedFile, UncheckedFile, run_rules_on_package,
}
import dream_quality/rules/code.{no_nested_case}

/// Lints one file. A rule with the input `AllFiles` also sees a second
/// file, which reports nothing.
pub fn lint_with_unchecked(
  checked: String,
  unchecked: String,
) -> List(FileOutcome) {
  let outcome =
    run_rules_on_package(
      [
        CheckedFile(read_path: checked, report_path: checked, skipped_rules: []),
        UncheckedFile(read_path: unchecked, report_path: unchecked),
      ],
      [no_nested_case(max_depth: 1)],
    )
  outcome.files
}
