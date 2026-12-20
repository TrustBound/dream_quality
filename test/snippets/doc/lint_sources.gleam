import dream_quality.{
  type FileOutcome, type RuleProblem, SourceFile, run_rules_on_sources,
  validate_rules,
}
import dream_quality/rules/code.{no_nested_case}
import gleam/result.{map}

/// Lints a module that is not saved to a file.
pub fn lint_unsaved(
  text: String,
) -> Result(List(FileOutcome), List(RuleProblem)) {
  use rules <- map(validate_rules([no_nested_case(max_depth: 1)]))
  run_rules_on_sources(
    [SourceFile(path: "src/shop/cart.gleam", source: text, skipped_rules: [])],
    rules,
  )
}
