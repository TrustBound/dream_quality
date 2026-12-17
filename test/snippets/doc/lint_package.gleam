import dream_quality.{
  type FileOutcome, CheckedFile, ContextFile, default_rules,
  run_rules_on_package,
}

/// Lints one file. A rule with the scope `AllFiles` also sees a second
/// file, which reports nothing.
pub fn lint_with_context(
  checked: String,
  context: String,
) -> List(FileOutcome) {
  run_rules_on_package(
    [
      CheckedFile(read_path: checked, report_path: checked, skipped_rules: []),
      ContextFile(read_path: context, report_path: context),
    ],
    default_rules(),
  )
}
