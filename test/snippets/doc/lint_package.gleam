import dream_quality.{
  type FileOutcome, CheckedFile, ContextFile, run_rules_on_package,
}
import dream_quality/rules/code.{no_nested_case}

/// Lints one file. A rule with the scope `AllFiles` also sees a second
/// file, which reports nothing.
pub fn lint_with_context(
  checked: String,
  context: String,
) -> List(FileOutcome) {
  let outcome =
    run_rules_on_package(
      [
        CheckedFile(read_path: checked, report_path: checked, skipped_rules: []),
        ContextFile(read_path: context, report_path: context),
      ],
      [no_nested_case(max_depth: 1)],
    )
  outcome.files
}
